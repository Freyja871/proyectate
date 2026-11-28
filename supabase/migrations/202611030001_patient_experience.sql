-- Ejecutar después de 202610210001_patient_portal.sql en el proyecto de CRIPH.
begin;
create table if not exists public.portal_informacion_paciente (
  organizacion_id uuid not null,
  tipo text not null check (tipo in ('centro','paciente','cita')),
  entidad_id uuid not null,
  datos jsonb not null default '{}'::jsonb check (jsonb_typeof(datos) = 'object'),
  actualizado_por uuid references auth.users(id) on delete set null,
  actualizado_en timestamptz not null default now(),
  primary key (organizacion_id,tipo,entidad_id)
);
alter table public.portal_informacion_paciente enable row level security;
revoke all on public.portal_informacion_paciente from public, anon, authenticated;

create or replace function public.admin_leer_informacion_portal(p_organizacion_id uuid,p_tipo text,p_entidad_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_datos jsonb;
begin
  if auth.uid() is null or not exists(select 1 from public.membresias m where m.usuario_id=auth.uid()
    and m.organizacion_id=p_organizacion_id and m.rol='admin' and m.activa) then
    raise exception using errcode='42501', message='Se requiere administración activa.';
  end if;
  if not ((p_tipo='centro' and p_entidad_id=p_organizacion_id)
    or (p_tipo='paciente' and exists(select 1 from public.pacientes where id=p_entidad_id and organizacion_id=p_organizacion_id))
    or (p_tipo='cita' and exists(select 1 from public.agenda_citas where id=p_entidad_id and organizacion_id=p_organizacion_id))) then
    raise exception 'El registro no pertenece a esta organización.';
  end if;
  select datos into v_datos from public.portal_informacion_paciente
    where organizacion_id=p_organizacion_id and tipo=p_tipo and entidad_id=p_entidad_id;
  return coalesce(v_datos,'{}'::jsonb);
end $$;

create or replace function public.admin_guardar_informacion_portal(p_organizacion_id uuid,p_tipo text,p_entidad_id uuid,p_datos jsonb)
returns void language plpgsql security definer set search_path = '' as $$
declare v_allowed text[]; v_key text; v_text text;
begin
  -- Reutiliza la comprobación de rol y pertenencia del registro antes de escribir.
  perform public.admin_leer_informacion_portal(p_organizacion_id,p_tipo,p_entidad_id);
  if p_datos is null or jsonb_typeof(p_datos)<>'object' then raise exception 'Datos inválidos.'; end if;
  v_allowed := case p_tipo
    when 'centro' then array['como_agendar','citas_telefono','citas_correo','citas_horario','indicaciones_telefono','indicaciones_correo','indicaciones_horario','soporte_telefono','soporte_correo','soporte_horario']
    when 'cita' then array['modalidad','lugar','enlace','preparacion']
    else array['estado_alergias'] end;
  for v_key in select jsonb_object_keys(p_datos) loop
    if not v_key=any(v_allowed) or jsonb_typeof(p_datos->v_key)<>'string' then raise exception 'Campo no permitido.'; end if;
    v_text := p_datos->>v_key;
    if length(v_text)>2000 then raise exception 'El texto excede el límite.'; end if;
    if v_key='estado_alergias' and v_text not in ('desconocido','refiere_ninguna','registradas') then raise exception 'Estado de alergias inválido.'; end if;
    if v_key='modalidad' and v_text not in ('','Por confirmar','Presencial','Videollamada','Telefónica') then raise exception 'Modalidad inválida.'; end if;
    if v_key='enlace' and v_text<>'' and v_text not like 'https://%' then raise exception 'El enlace debe comenzar con https://'; end if;
  end loop;
  insert into public.portal_informacion_paciente(organizacion_id,tipo,entidad_id,datos,actualizado_por)
  values(p_organizacion_id,p_tipo,p_entidad_id,p_datos,auth.uid())
  on conflict(organizacion_id,tipo,entidad_id) do update set datos=excluded.datos,actualizado_por=auth.uid(),actualizado_en=now();
end $$;

-- Conserva la lectura clínica anterior y sus comprobaciones. La envoltura solo
-- añade campos publicados por administración. No cambia cuentas ni vínculos.
do $$ begin
  if to_regprocedure('public.paciente_leer_portal_base_v1(uuid)') is null then
    alter function public.paciente_leer_portal(uuid) rename to paciente_leer_portal_base_v1;
  end if;
end $$;
revoke all on function public.paciente_leer_portal_base_v1(uuid) from public, anon, authenticated;

create or replace function public.paciente_leer_portal(p_organizacion_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v_result jsonb; v_patient uuid; v_config jsonb; v_allergy text; v_appointments jsonb;
begin
  -- La función base valida auth.uid, membresía activa y vínculo a un expediente.
  v_result := public.paciente_leer_portal_base_v1(p_organizacion_id);
  v_patient := (v_result->'paciente'->>'id')::uuid;
  select datos into v_config from public.portal_informacion_paciente where organizacion_id=p_organizacion_id and tipo='centro' and entidad_id=p_organizacion_id;
  select datos->>'estado_alergias' into v_allergy from public.portal_informacion_paciente where organizacion_id=p_organizacion_id and tipo='paciente' and entidad_id=v_patient;
  if jsonb_array_length(coalesce(v_result->'alergias','[]'::jsonb))>0 then v_allergy:='registradas'; end if;
  select coalesce(jsonb_agg(item || coalesce(info.datos,'{}'::jsonb) order by item->>'programada_en',item->>'id'),'[]'::jsonb)
    into v_appointments
    from jsonb_array_elements(coalesce(v_result->'citas','[]'::jsonb)) as rows(item)
    left join public.portal_informacion_paciente info on info.organizacion_id=p_organizacion_id and info.tipo='cita' and info.entidad_id=(item->>'id')::uuid;
  v_result := jsonb_set(v_result,'{paciente,estado_alergias}',to_jsonb(coalesce(v_allergy,'desconocido')));
  return v_result || jsonb_build_object('atencion',coalesce(v_config,'{}'::jsonb),'citas',v_appointments);
end $$;

revoke all on function public.admin_leer_informacion_portal(uuid,text,uuid) from public,anon;
revoke all on function public.admin_guardar_informacion_portal(uuid,text,uuid,jsonb) from public,anon;
revoke all on function public.paciente_leer_portal(uuid) from public,anon;
grant execute on function public.admin_leer_informacion_portal(uuid,text,uuid) to authenticated;
grant execute on function public.admin_guardar_informacion_portal(uuid,text,uuid,jsonb) to authenticated;
grant execute on function public.paciente_leer_portal(uuid) to authenticated;
notify pgrst,'reload schema';
commit;
