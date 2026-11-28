-- Portal de pacientes: vínculo explícito de cuenta, lectura propia y gestión admin.
-- Requiere las migraciones anteriores de APPCRIPH, incluida la agenda 005.
begin;

-- Conserva los roles permitidos por el despliegue y añade paciente si falta.
do $$
declare v_check text;
begin
  select pg_get_expr(c.conbin, c.conrelid) into v_check
  from pg_constraint c
  where c.conrelid = 'public.membresias'::regclass
    and c.conname = 'membresias_rol_check' and c.contype = 'c';
  if v_check is not null and v_check not like '%''paciente''%' then
    alter table public.membresias drop constraint membresias_rol_check;
    execute format('alter table public.membresias add constraint membresias_rol_check check ((%s) or rol = %L)', v_check, 'paciente');
  end if;
end $$;

create table if not exists public.portal_paciente_accesos (
  organizacion_id uuid not null,
  paciente_id uuid not null references public.pacientes(id) on delete cascade,
  usuario_id uuid not null references auth.users(id) on delete cascade,
  vinculado_por uuid references auth.users(id) on delete set null,
  creado_en timestamptz not null default now(),
  primary key (organizacion_id, paciente_id),
  unique (organizacion_id, usuario_id)
);

alter table public.portal_paciente_accesos enable row level security;
-- La tabla de vínculos solo se gestiona mediante las RPC verificadas abajo.
revoke all on table public.portal_paciente_accesos from public, anon, authenticated;

grant usage on schema public to authenticated;
grant select (organizacion_id, usuario_id, rol, activa) on public.membresias to authenticated;
alter table public.membresias enable row level security;
drop policy if exists portal_paciente_ver_membresia_propia on public.membresias;
create policy portal_paciente_ver_membresia_propia on public.membresias
for select to authenticated
using (usuario_id = (select auth.uid()) and rol = 'paciente' and activa = true);

create or replace function public.portal_es_paciente_en(p_organizacion_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select auth.uid() is not null and exists (
    select 1 from public.membresias m
    where m.usuario_id = auth.uid() and m.organizacion_id = p_organizacion_id
      and m.rol = 'paciente'
  );
$$;
revoke all on function public.portal_es_paciente_en(uuid) from public, anon;
grant execute on function public.portal_es_paciente_en(uuid) to authenticated;

-- Aunque exista una política permisiva antigua por organización, el paciente
-- no accede a tablas clínicas directamente. La lectura propia usa una RPC.
-- El personal conserva sus políticas; no se agrega ningún permiso de escritura.
do $$
declare v_table text;
begin
  foreach v_table in array array['pacientes', 'alergias_pacientes',
    'contactos_emergencia', 'consultas_medicas', 'notas_consulta', 'recetas',
    'detalles_receta', 'signos_vitales', 'agenda_citas'] loop
    execute format('alter table public.%I enable row level security', v_table);
    execute format('drop policy if exists portal_paciente_solo_rpc on public.%I', v_table);
    execute format(
      'create policy portal_paciente_solo_rpc on public.%1$I as restrictive '
      'for all to authenticated using (not public.portal_es_paciente_en(%1$I.organizacion_id)) '
      'with check (not public.portal_es_paciente_en(%1$I.organizacion_id))', v_table);
  end loop;
end $$;

create or replace function public.admin_consultar_acceso_paciente(
  p_organizacion_id uuid, p_paciente_id uuid
) returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare v_result jsonb;
begin
  if auth.uid() is null or not exists (
    select 1 from public.membresias m where m.usuario_id = auth.uid()
      and m.organizacion_id = p_organizacion_id and m.rol = 'admin' and m.activa = true
  ) then raise exception using errcode = '42501', message = 'Se requiere administración activa en esta organización.';
  end if;
  if not exists (select 1 from public.pacientes p where p.id = p_paciente_id
    and p.organizacion_id = p_organizacion_id) then
    raise exception 'El expediente no pertenece a esta organización.';
  end if;
  select jsonb_build_object('usuario_id', a.usuario_id, 'correo', u.email,
    'activa', exists(select 1 from public.membresias m where m.usuario_id = a.usuario_id
      and m.organizacion_id = a.organizacion_id and m.rol = 'paciente' and m.activa = true))
  into v_result from public.portal_paciente_accesos a
  join auth.users u on u.id = a.usuario_id
  where a.organizacion_id = p_organizacion_id and a.paciente_id = p_paciente_id;
  return v_result;
end;
$$;

create or replace function public.admin_vincular_acceso_paciente(
  p_organizacion_id uuid, p_paciente_id uuid, p_correo text,
  p_numero_registro text default null
) returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  v_usuario_id uuid;
  v_correo text;
  v_nombre text;
  v_otro_usuario uuid;
  v_membresia public.membresias%rowtype;
  v_numero public.membresias%rowtype;
begin
  if auth.uid() is null or not exists (
    select 1 from public.membresias m where m.usuario_id = auth.uid()
      and m.organizacion_id = p_organizacion_id and m.rol = 'admin' and m.activa = true
  ) then raise exception using errcode = '42501', message = 'Se requiere administración activa en esta organización.';
  end if;
  select trim(concat_ws(' ', p.nombre, p.apellidos)) into v_nombre
  from public.pacientes p where p.id = p_paciente_id
    and p.organizacion_id = p_organizacion_id and p.activo = true for update;
  if not found then raise exception 'El expediente no está activo en esta organización.'; end if;
  if nullif(trim(p_correo), '') is null then raise exception 'Escribe el correo de la cuenta del paciente.'; end if;

  select u.id, lower(u.email) into v_usuario_id, v_correo
  from auth.users u where lower(u.email) = lower(trim(p_correo));
  if not found then raise exception 'No existe una cuenta con ese correo. Crea primero la cuenta del paciente.'; end if;

  select a.usuario_id into v_otro_usuario from public.portal_paciente_accesos a
  where a.organizacion_id = p_organizacion_id and a.paciente_id = p_paciente_id;
  if found and v_otro_usuario <> v_usuario_id then
    raise exception 'El expediente ya tiene otra cuenta. Quita la vinculación anterior antes de cambiarla.';
  end if;
  if exists (select 1 from public.portal_paciente_accesos a
    where a.organizacion_id = p_organizacion_id and a.usuario_id = v_usuario_id
      and a.paciente_id <> p_paciente_id) then
    raise exception 'Esta cuenta ya está vinculada con otro expediente en la organización.';
  end if;

  select m.* into v_membresia from public.membresias m
  where m.usuario_id = v_usuario_id and m.organizacion_id = p_organizacion_id for update;
  if found then
    if v_membresia.rol <> 'paciente' then
      raise exception 'Esta cuenta pertenece al personal. Utiliza una cuenta de paciente; su rol no se modificó.';
    end if;
    update public.membresias set activa = true where id = v_membresia.id;
  else
    if nullif(trim(p_numero_registro), '') is null then
      raise exception 'Escribe un número de acceso único para crear la membresía del paciente.';
    end if;
    -- Respeta el tipo real de numero_empleado (texto o número) en el despliegue.
    v_numero := jsonb_populate_record(null::public.membresias,
      jsonb_build_object('numero_empleado', trim(p_numero_registro)));
    insert into public.usuarios(id, nombre_completo, correo)
    values (v_usuario_id, coalesce(nullif(v_nombre, ''), 'Paciente'), v_correo)
    on conflict (id) do nothing;
    insert into public.membresias(usuario_id, organizacion_id, numero_empleado, rol, activa)
    values (v_usuario_id, p_organizacion_id, v_numero.numero_empleado, 'paciente', true);
  end if;

  insert into public.portal_paciente_accesos(organizacion_id, paciente_id, usuario_id, vinculado_por)
  values (p_organizacion_id, p_paciente_id, v_usuario_id, auth.uid())
  on conflict (organizacion_id, paciente_id) do nothing;
  return v_usuario_id;
end;
$$;

create or replace function public.admin_desvincular_acceso_paciente(
  p_organizacion_id uuid, p_paciente_id uuid
) returns void language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is null or not exists (
    select 1 from public.membresias m where m.usuario_id = auth.uid()
      and m.organizacion_id = p_organizacion_id and m.rol = 'admin' and m.activa = true
  ) then raise exception using errcode = '42501', message = 'Se requiere administración activa en esta organización.';
  end if;
  if not exists (select 1 from public.pacientes p where p.id = p_paciente_id
    and p.organizacion_id = p_organizacion_id) then
    raise exception 'El expediente no pertenece a esta organización.';
  end if;
  -- No elimina la cuenta, la membresía ni los datos clínicos.
  delete from public.portal_paciente_accesos where organizacion_id = p_organizacion_id
    and paciente_id = p_paciente_id;
end;
$$;

create or replace function public.paciente_leer_portal(p_organizacion_id uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare v_paciente_id uuid; v_result jsonb;
begin
  if auth.uid() is null or not exists (
    select 1 from public.membresias m where m.usuario_id = auth.uid()
      and m.organizacion_id = p_organizacion_id and m.rol = 'paciente' and m.activa = true
  ) then
    raise exception using errcode = '42501', message = 'Se requiere una membresía activa de paciente.';
  end if;
  select a.paciente_id into v_paciente_id from public.portal_paciente_accesos a
  join public.pacientes p on p.id = a.paciente_id and p.organizacion_id = a.organizacion_id
  where a.usuario_id = auth.uid() and a.organizacion_id = p_organizacion_id and p.activo = true;
  if v_paciente_id is null then raise exception 'PORTAL_SIN_VINCULO'; end if;

  with patient_signs as (
    select s.consulta_id, s.medidos_en, jsonb_build_object(
      'consulta_id', s.consulta_id, 'medidos_en', s.medidos_en,
      'peso_kg', s.peso_kg, 'estatura_cm', s.estatura_cm,
      'presion_sistolica', s.presion_sistolica, 'presion_diastolica', s.presion_diastolica,
      'temperatura_c', s.temperatura_c, 'saturacion_o2', s.saturacion_o2,
      'registrado_por_nombre', coalesce(nullif(trim(u.nombre_completo), ''), 'Personal de salud'),
      'medico_nombre', md.nombre_completo,
      'receta_ids', coalesce((select jsonb_agg(r.id order by r.id) from public.recetas r
        where r.consulta_id = cm.id and r.organizacion_id = p_organizacion_id), '[]'::jsonb)
    ) as data from public.signos_vitales s
    left join public.usuarios u on u.id = s.registrado_por
    left join public.consultas_medicas cm on cm.id = s.consulta_id
      and cm.organizacion_id = p_organizacion_id and cm.paciente_id = v_paciente_id
    left join public.usuarios md on md.id = cm.medico_id
    where s.organizacion_id = p_organizacion_id and s.paciente_id = v_paciente_id
  ), patient_recipes as (
    select r.id, r.consulta_id from public.recetas r
    join public.consultas_medicas cm on cm.id = r.consulta_id
      and cm.organizacion_id = r.organizacion_id
    where r.organizacion_id = p_organizacion_id and cm.paciente_id = v_paciente_id
  ), consultation_rows as (
    select cm.iniciada_en, cm.id, jsonb_build_object(
      'id', cm.id, 'iniciada_en', cm.iniciada_en, 'motivo_visita', cm.motivo_visita,
      'medico_nombre', coalesce(nullif(trim(md.nombre_completo), ''), 'Médico'),
      'nota_consulta', (select jsonb_build_object('diagnostico', n.diagnostico,
        'plan_tratamiento', n.plan_tratamiento, 'nota', n.nota)
        from public.notas_consulta n where n.consulta_id = cm.id
          and n.organizacion_id = p_organizacion_id order by n.version desc limit 1),
      'signos_vitales', (select s.data from patient_signs s where s.consulta_id = cm.id
        order by s.medidos_en desc limit 1),
      'receta_ids', coalesce((select jsonb_agg(r.id order by r.id) from patient_recipes r
        where r.consulta_id = cm.id), '[]'::jsonb),
      'recetas', coalesce((select jsonb_agg(jsonb_build_object(
        'medicamento', d.medicamento, 'concentracion', d.concentracion, 'dosis', d.dosis,
        'via', d.via, 'frecuencia', d.frecuencia, 'duracion', d.duracion,
        'indicaciones', d.indicaciones) order by r.id, d.medicamento)
        from patient_recipes r join public.detalles_receta d on d.receta_id = r.id
          and d.organizacion_id = p_organizacion_id where r.consulta_id = cm.id), '[]'::jsonb)
    ) as data from public.consultas_medicas cm
    left join public.usuarios md on md.id = cm.medico_id
    where cm.organizacion_id = p_organizacion_id and cm.paciente_id = v_paciente_id
  )
  select jsonb_build_object(
    'paciente', jsonb_build_object('id', p.id, 'organizacion_id', p.organizacion_id,
      'nombre', p.nombre, 'apellidos', p.apellidos, 'curp', p.curp,
      'fecha_nacimiento', p.fecha_nacimiento, 'sexo_biologico', p.sexo_biologico,
      'tipo_sangre', p.tipo_sangre),
    'alergias', coalesce((select jsonb_agg(jsonb_build_object('sustancia', a.sustancia,
      'reaccion', a.reaccion, 'gravedad', a.gravedad) order by a.sustancia)
      from public.alergias_pacientes a where a.organizacion_id = p_organizacion_id
        and a.paciente_id = v_paciente_id and a.activa = true), '[]'::jsonb),
    'contactos_emergencia', coalesce((select jsonb_agg(jsonb_build_object(
      'nombre', c.nombre, 'parentesco', c.parentesco, 'telefono', c.telefono)
      order by c.prioridad, c.nombre) from public.contactos_emergencia c
      where c.organizacion_id = p_organizacion_id and c.paciente_id = v_paciente_id), '[]'::jsonb),
    'consultas', coalesce((select jsonb_agg(c.data order by c.iniciada_en desc, c.id)
      from consultation_rows c), '[]'::jsonb),
    'signos_vitales', coalesce((select jsonb_agg(s.data order by s.medidos_en desc)
      from patient_signs s), '[]'::jsonb),
    'citas', coalesce((select jsonb_agg(jsonb_build_object(
      'id', a.id, 'programada_en', a.programada_en, 'motivo', a.motivo, 'estado', a.estado,
      'medico_nombre', coalesce(nullif(trim(md.nombre_completo), ''), 'Médico'))
      order by a.programada_en, a.id) from public.agenda_citas a
      left join public.usuarios md on md.id = a.medico_id
      where a.organizacion_id = p_organizacion_id and a.paciente_id = v_paciente_id), '[]'::jsonb)
  ) into v_result from public.pacientes p
  where p.id = v_paciente_id and p.organizacion_id = p_organizacion_id and p.activo = true;
  return v_result;
end;
$$;

revoke all on function public.admin_consultar_acceso_paciente(uuid, uuid) from public, anon;
revoke all on function public.admin_vincular_acceso_paciente(uuid, uuid, text, text) from public, anon;
revoke all on function public.admin_desvincular_acceso_paciente(uuid, uuid) from public, anon;
revoke all on function public.paciente_leer_portal(uuid) from public, anon;
grant execute on function public.admin_consultar_acceso_paciente(uuid, uuid) to authenticated;
grant execute on function public.admin_vincular_acceso_paciente(uuid, uuid, text, text) to authenticated;
grant execute on function public.admin_desvincular_acceso_paciente(uuid, uuid) to authenticated;
grant execute on function public.paciente_leer_portal(uuid) to authenticated;

create index if not exists portal_consultas_paciente_fecha_idx
  on public.consultas_medicas(organizacion_id, paciente_id, iniciada_en desc);
create index if not exists portal_signos_paciente_fecha_idx
  on public.signos_vitales(organizacion_id, paciente_id, medidos_en desc);

notify pgrst, 'reload schema';
commit;
