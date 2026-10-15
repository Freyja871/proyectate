-- Alta y edición del Panel 1 exclusivas del rol admin.
-- Médicos y enfermería conservan acceso de lectura, nunca escritura.
begin;

alter table public.pacientes enable row level security;
alter table public.alergias_pacientes enable row level security;
alter table public.contactos_emergencia enable row level security;

do $$
declare
  table_name text;
  action_name text;
begin
  foreach table_name in array array[
    'pacientes', 'alergias_pacientes', 'contactos_emergencia'
  ] loop
    execute format(
      'drop policy if exists admin_select_panel1_%1$s on public.%1$I',
      table_name
    );
    execute format(
      'create policy admin_select_panel1_%1$s on public.%1$I '
      'for select to authenticated using (exists ('
      'select 1 from public.membresias m '
      'where m.usuario_id = (select auth.uid()) '
      'and m.organizacion_id = %1$I.organizacion_id '
      'and m.activa = true and m.rol = %2$L))',
      table_name, 'admin'
    );

    foreach action_name in array array['insert', 'update', 'delete'] loop
      execute format(
        'drop policy if exists admin_%1$s_panel1_%2$s on public.%2$I',
        action_name, table_name
      );
      execute format(
        'drop policy if exists solo_admin_%1$s_panel1_%2$s on public.%2$I',
        action_name, table_name
      );

      if action_name = 'insert' then
        execute format(
          'create policy admin_insert_panel1_%1$s on public.%1$I '
          'for insert to authenticated with check (exists ('
          'select 1 from public.membresias m '
          'where m.usuario_id = (select auth.uid()) '
          'and m.organizacion_id = %1$I.organizacion_id '
          'and m.activa = true and m.rol = %2$L))',
          table_name, 'admin'
        );
        execute format(
          'create policy solo_admin_insert_panel1_%1$s on public.%1$I '
          'as restrictive for insert to authenticated with check (exists ('
          'select 1 from public.membresias m '
          'where m.usuario_id = (select auth.uid()) '
          'and m.organizacion_id = %1$I.organizacion_id '
          'and m.activa = true and m.rol = %2$L))',
          table_name, 'admin'
        );
      elsif action_name = 'update' then
        execute format(
          'create policy admin_update_panel1_%1$s on public.%1$I '
          'for update to authenticated using (exists ('
          'select 1 from public.membresias m '
          'where m.usuario_id = (select auth.uid()) '
          'and m.organizacion_id = %1$I.organizacion_id '
          'and m.activa = true and m.rol = %2$L)) '
          'with check (exists (select 1 from public.membresias m '
          'where m.usuario_id = (select auth.uid()) '
          'and m.organizacion_id = %1$I.organizacion_id '
          'and m.activa = true and m.rol = %2$L))',
          table_name, 'admin'
        );
        execute format(
          'create policy solo_admin_update_panel1_%1$s on public.%1$I '
          'as restrictive for update to authenticated using (exists ('
          'select 1 from public.membresias m '
          'where m.usuario_id = (select auth.uid()) '
          'and m.organizacion_id = %1$I.organizacion_id '
          'and m.activa = true and m.rol = %2$L)) '
          'with check (exists (select 1 from public.membresias m '
          'where m.usuario_id = (select auth.uid()) '
          'and m.organizacion_id = %1$I.organizacion_id '
          'and m.activa = true and m.rol = %2$L))',
          table_name, 'admin'
        );
      else
        execute format(
          'create policy admin_delete_panel1_%1$s on public.%1$I '
          'for delete to authenticated using (exists ('
          'select 1 from public.membresias m '
          'where m.usuario_id = (select auth.uid()) '
          'and m.organizacion_id = %1$I.organizacion_id '
          'and m.activa = true and m.rol = %2$L))',
          table_name, 'admin'
        );
        execute format(
          'create policy solo_admin_delete_panel1_%1$s on public.%1$I '
          'as restrictive for delete to authenticated using (exists ('
          'select 1 from public.membresias m '
          'where m.usuario_id = (select auth.uid()) '
          'and m.organizacion_id = %1$I.organizacion_id '
          'and m.activa = true and m.rol = %2$L))',
          table_name, 'admin'
        );
      end if;
    end loop;
  end loop;
end;
$$;

create or replace function public.admin_guardar_paciente_panel1(
  p_organizacion_id uuid,
  p_paciente_id uuid,
  p_curp text,
  p_nombre text,
  p_apellidos text,
  p_fecha_nacimiento date,
  p_sexo_biologico text,
  p_tipo_sangre text,
  p_alergias jsonb,
  p_contacto_nombre text,
  p_contacto_parentesco text,
  p_contacto_telefono text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  saved_patient_id uuid;
  contact_name text := nullif(trim(p_contacto_nombre), '');
  contact_phone text := nullif(trim(p_contacto_telefono), '');
begin
  if auth.uid() is null or not exists (
    select 1 from public.membresias m
    where m.usuario_id = (select auth.uid())
      and m.organizacion_id = p_organizacion_id
      and m.activa = true
      and m.rol = 'admin'
  ) then
    raise exception 'Solo administración puede registrar o editar datos del Panel 1'
      using errcode = '42501';
  end if;

  if length(trim(coalesce(p_curp, ''))) <> 18
     or nullif(trim(p_nombre), '') is null
     or nullif(trim(p_apellidos), '') is null then
    raise exception 'CURP, nombre y apellidos son obligatorios; la CURP debe tener 18 caracteres'
      using errcode = '22023';
  end if;
  if p_fecha_nacimiento is not null and p_fecha_nacimiento > current_date then
    raise exception 'La fecha de nacimiento no puede estar en el futuro'
      using errcode = '22023';
  end if;
  if (contact_name is null) <> (contact_phone is null) then
    raise exception 'El contacto de emergencia requiere nombre y teléfono'
      using errcode = '22023';
  end if;

  if p_paciente_id is null then
    insert into public.pacientes (
      organizacion_id, curp, nombre, apellidos, fecha_nacimiento,
      sexo_biologico, tipo_sangre, activo
    ) values (
      p_organizacion_id, upper(trim(p_curp)), trim(p_nombre), trim(p_apellidos),
      p_fecha_nacimiento, nullif(trim(p_sexo_biologico), ''),
      nullif(trim(p_tipo_sangre), ''), true
    ) returning id into saved_patient_id;
  else
    update public.pacientes
    set curp = upper(trim(p_curp)),
        nombre = trim(p_nombre),
        apellidos = trim(p_apellidos),
        fecha_nacimiento = p_fecha_nacimiento,
        sexo_biologico = nullif(trim(p_sexo_biologico), ''),
        tipo_sangre = nullif(trim(p_tipo_sangre), '')
    where id = p_paciente_id
      and organizacion_id = p_organizacion_id
      and activo = true
    returning id into saved_patient_id;

    if saved_patient_id is null then
      raise exception 'No se encontró un paciente activo en esta organización'
        using errcode = 'P0002';
    end if;
  end if;

  delete from public.alergias_pacientes
  where organizacion_id = p_organizacion_id
    and paciente_id = saved_patient_id;

  if jsonb_typeof(coalesce(p_alergias, '[]'::jsonb)) <> 'array' then
    raise exception 'La lista de alergias debe ser un arreglo'
      using errcode = '22023';
  end if;

  insert into public.alergias_pacientes (
    organizacion_id, paciente_id, sustancia, activa
  )
  select p_organizacion_id, saved_patient_id, allergy.value, true
  from (
    select distinct nullif(trim(value), '') as value
    from jsonb_array_elements_text(coalesce(p_alergias, '[]'::jsonb)) as item(value)
  ) allergy
  where allergy.value is not null;

  delete from public.contactos_emergencia
  where organizacion_id = p_organizacion_id
    and paciente_id = saved_patient_id;

  if contact_name is not null then
    insert into public.contactos_emergencia (
      organizacion_id, paciente_id, nombre, parentesco, telefono, prioridad
    ) values (
      p_organizacion_id, saved_patient_id, contact_name,
      nullif(trim(p_contacto_parentesco), ''), contact_phone, 1
    );
  end if;

  return saved_patient_id;
end;
$$;

revoke all on function public.admin_guardar_paciente_panel1(
  uuid, uuid, text, text, text, date, text, text, jsonb, text, text, text
) from public, anon;
grant execute on function public.admin_guardar_paciente_panel1(
  uuid, uuid, text, text, text, date, text, text, jsonb, text, text, text
) to authenticated;

commit;
