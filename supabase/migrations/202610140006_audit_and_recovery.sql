-- Registro de cambios y recuperación de versiones para citas y expedientes.
-- Los snapshots contienen datos clínicos y quedan aislados por organización.
begin;

create table if not exists public.registro_cambios (
  id uuid primary key default gen_random_uuid(),
  organizacion_id uuid not null,
  tabla text not null,
  registro_id text not null,
  clave jsonb not null,
  accion text not null check (accion in ('INSERT', 'UPDATE', 'DELETE')),
  actor_id uuid references auth.users(id) on delete set null,
  cambiado_en timestamptz not null default now(),
  antes jsonb,
  despues jsonb,
  restaurado_en timestamptz,
  restaurado_por uuid references auth.users(id) on delete set null
);

create index if not exists registro_cambios_org_fecha_idx
  on public.registro_cambios (organizacion_id, cambiado_en desc);
create index if not exists registro_cambios_tabla_registro_idx
  on public.registro_cambios (tabla, registro_id, cambiado_en desc);

alter table public.registro_cambios enable row level security;
revoke all on public.registro_cambios from anon, authenticated;
grant select on public.registro_cambios to authenticated;

drop policy if exists registro_cambios_select_personal_activo
  on public.registro_cambios;
create policy registro_cambios_select_personal_activo
  on public.registro_cambios
  for select to authenticated
  using (exists (
    select 1 from public.membresias m
    where m.usuario_id = (select auth.uid())
      and m.organizacion_id = registro_cambios.organizacion_id
      and m.activa = true
      and m.rol = 'admin'
  ));

create or replace function public.registrar_cambio_expediente()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  old_row jsonb;
  new_row jsonb;
  organization_id uuid;
  record_id text;
  record_key jsonb := '{}'::jsonb;
  source_row jsonb;
  primary_key_column text;
begin
  if tg_op = 'DELETE' then
    old_row := to_jsonb(old);
    organization_id := (old_row ->> 'organizacion_id')::uuid;
    source_row := old_row;
  else
    new_row := to_jsonb(new);
    organization_id := (new_row ->> 'organizacion_id')::uuid;
    source_row := new_row;
    if tg_op = 'UPDATE' then old_row := to_jsonb(old); end if;
  end if;

  for primary_key_column in
    select a.attname
    from pg_index i
    cross join lateral unnest(i.indkey) with ordinality as key_column(attnum, ordinality)
    join pg_attribute a on a.attrelid = i.indrelid and a.attnum = key_column.attnum
    where i.indrelid = tg_relid and i.indisprimary
    order by key_column.ordinality
  loop
    record_key := record_key || jsonb_build_object(
      primary_key_column, source_row -> primary_key_column
    );
  end loop;
  record_id := coalesce(record_key ->> 'id', record_key::text);

  if organization_id is null or record_key = '{}'::jsonb then
    raise exception 'No se pudo determinar organización o clave para auditoría';
  end if;

  insert into public.registro_cambios (
    organizacion_id, tabla, registro_id, clave, accion, actor_id, antes, despues
  ) values (
    organization_id, tg_table_name, record_id, record_key, tg_op,
    auth.uid(), old_row, new_row
  );

  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

revoke all on function public.registrar_cambio_expediente() from public;

do $$
declare
  table_name text;
begin
  foreach table_name in array array[
    'agenda_citas',
    'pacientes',
    'alergias_pacientes',
    'contactos_emergencia',
    'consultas_medicas',
    'notas_consulta',
    'signos_vitales',
    'recetas',
    'detalles_receta'
  ] loop
    if to_regclass(format('public.%I', table_name)) is not null
       and exists (
         select 1 from pg_attribute a
         where a.attrelid = to_regclass(format('public.%I', table_name))
           and a.attname = 'organizacion_id'
           and a.attnum > 0 and not a.attisdropped
       )
       and exists (
         select 1 from pg_index i
         where i.indrelid = to_regclass(format('public.%I', table_name))
           and i.indisprimary
       ) then
      execute format('drop trigger if exists auditar_cambios on public.%I', table_name);
      execute format(
        'create trigger auditar_cambios after insert or update or delete on public.%I '
        'for each row execute function public.registrar_cambio_expediente()',
        table_name
      );
    end if;
  end loop;
end;
$$;

create or replace function public.restaurar_cambio(p_cambio_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  audit_row public.registro_cambios%rowtype;
  target_table text;
  insert_columns text;
  update_columns text;
  update_values text;
  key_predicate text;
  target_exists boolean;
  restored_snapshot jsonb;
  next_note_version bigint;
begin
  if auth.uid() is null then raise exception 'Inicia sesión para recuperar datos'; end if;

  select * into audit_row
  from public.registro_cambios
  where id = p_cambio_id
  for update;

  if not found then raise exception 'El cambio ya no está disponible'; end if;
  if audit_row.restaurado_en is not null then
    raise exception 'Este cambio ya fue recuperado';
  end if;
  if audit_row.accion not in ('UPDATE', 'DELETE') or audit_row.antes is null then
    raise exception 'Solo se pueden recuperar modificaciones o eliminaciones';
  end if;
  if (audit_row.antes ->> 'organizacion_id') is distinct from audit_row.organizacion_id::text then
    raise exception 'La versión anterior no coincide con la organización';
  end if;
  if not exists (
    select 1 from public.membresias m
    where m.usuario_id = (select auth.uid())
      and m.organizacion_id = audit_row.organizacion_id
      and m.activa = true
      and m.rol = 'admin'
  ) then
    raise exception 'Solo un médico activo de la organización puede recuperar datos';
  end if;
  if audit_row.tabla not in (
    'agenda_citas', 'pacientes', 'alergias_pacientes', 'contactos_emergencia',
    'consultas_medicas', 'notas_consulta', 'signos_vitales', 'recetas', 'detalles_receta'
  ) then
    raise exception 'La tabla de este cambio no se puede recuperar desde la app';
  end if;
  target_table := audit_row.tabla;

  select string_agg(
    format(
      'target.%1$I = (jsonb_populate_record(null::public.%2$I, $1)).%1$I',
      a.attname, target_table
    ),
    ' and ' order by key_column.ordinality
  ) into key_predicate
  from pg_index i
  cross join lateral unnest(i.indkey) with ordinality as key_column(attnum, ordinality)
  join pg_attribute a on a.attrelid = i.indrelid and a.attnum = key_column.attnum
  where i.indrelid = to_regclass(format('public.%I', target_table))
    and i.indisprimary;
  if key_predicate is null then raise exception 'La tabla ya no tiene clave primaria'; end if;

  select string_agg(format('%I', a.attname), ', ' order by a.attnum),
         string_agg(format('source.%I', a.attname), ', ' order by a.attnum)
    into update_columns, update_values
  from pg_attribute a
  where a.attrelid = to_regclass(format('public.%I', target_table))
    and a.attnum > 0 and not a.attisdropped and a.attgenerated = ''
    and a.attname <> 'organizacion_id';

  if target_table = 'notas_consulta' then
    -- Clinical notes are versioned: recovery creates a new latest version
    -- instead of rewriting an earlier signed/recorded version.
    execute 'select coalesce(max(version), 0) + 1 from public.notas_consulta where consulta_id = $1::uuid and organizacion_id = $2'
      into next_note_version
      using audit_row.antes ->> 'consulta_id', audit_row.organizacion_id;
    restored_snapshot := jsonb_set(
      audit_row.antes, '{version}', to_jsonb(next_note_version), true
    );
    select string_agg(format('%I', a.attname), ', ' order by a.attnum)
      into insert_columns
    from pg_attribute a
    where a.attrelid = to_regclass('public.notas_consulta')
      and a.attnum > 0 and not a.attisdropped and a.attgenerated = '';
    execute format(
      'insert into public.notas_consulta (%1$s) select %1$s '
      'from jsonb_populate_record(null::public.notas_consulta, $1)',
      insert_columns
    ) using restored_snapshot;
  elsif audit_row.accion = 'DELETE' then
    execute format(
      'select exists (select 1 from public.%1$I as target where %2$s '
      'and target.organizacion_id = $2)',
      target_table, key_predicate
    ) into target_exists using audit_row.clave, audit_row.organizacion_id;
    if target_exists then raise exception 'El registro ya existe; no se duplicó'; end if;
    select string_agg(format('%I', a.attname), ', ' order by a.attnum)
      into insert_columns
    from pg_attribute a
    where a.attrelid = to_regclass(format('public.%I', target_table))
      and a.attnum > 0 and not a.attisdropped and a.attgenerated = '';
    execute format(
      'insert into public.%1$I (%2$s) select %2$s '
      'from jsonb_populate_record(null::public.%1$I, $1)',
      target_table, insert_columns
    ) using audit_row.antes;
  else
    execute format(
      'select exists (select 1 from public.%1$I as target where %2$s '
      'and target.organizacion_id = $2)',
      target_table, key_predicate
    ) into target_exists using audit_row.clave, audit_row.organizacion_id;
    if not target_exists then
      raise exception 'El registro ya no existe o pertenece a otra organización';
    end if;
    if update_columns is null then raise exception 'No hay campos recuperables'; end if;
    execute format(
      'update public.%1$I as target set (%2$s) = '
      '(select %3$s from jsonb_populate_record(null::public.%1$I, $1) as source) '
      'where %4$s and target.organizacion_id = $2',
      target_table, update_columns, update_values,
      replace(key_predicate, '$1', '$3')
    ) using audit_row.antes, audit_row.organizacion_id, audit_row.clave;
  end if;

  update public.registro_cambios
  set restaurado_en = now(), restaurado_por = auth.uid()
  where id = audit_row.id;
end;
$$;

revoke all on function public.restaurar_cambio(uuid) from public;
grant execute on function public.restaurar_cambio(uuid) to authenticated;

create or replace function public.crear_respaldo_organizacion(p_organizacion_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  table_name text;
  table_rows jsonb;
  tables jsonb := '{}'::jsonb;
begin
  if auth.uid() is null or not exists (
    select 1 from public.membresias m
    where m.usuario_id = (select auth.uid())
      and m.organizacion_id = p_organizacion_id
      and m.activa = true
      and m.rol = 'admin'
  ) then
    raise exception 'No tienes acceso a esta organización';
  end if;

  foreach table_name in array array[
    'pacientes', 'alergias_pacientes', 'contactos_emergencia',
    'consultas_medicas', 'notas_consulta', 'signos_vitales',
    'recetas', 'detalles_receta', 'agenda_citas', 'registro_cambios'
  ] loop
    if to_regclass(format('public.%I', table_name)) is not null then
      execute format(
        'select coalesce(jsonb_agg(to_jsonb(row_data)), ''[]''::jsonb) '
        'from public.%1$I as row_data where organizacion_id = $1',
        table_name
      ) into table_rows using p_organizacion_id;
      tables := tables || jsonb_build_object(table_name, table_rows);
    end if;
  end loop;

  return jsonb_build_object(
    'formato', 'criph-backup-v1',
    'creado_en', now(),
    'organizacion_id', p_organizacion_id,
    'tablas', tables
  );
end;
$$;

revoke all on function public.crear_respaldo_organizacion(uuid) from public;
grant execute on function public.crear_respaldo_organizacion(uuid) to authenticated;

commit;
