-- Staff provisioning is orchestrated by the authenticated admin-staff-accounts
-- Edge Function. Auth service credentials never reach the Flutter client.
begin;

create or replace function public.admin_preparar_personal(
 p_solicitud uuid, p_actor uuid, p_org uuid, p_correo text,
 p_nombre text, p_numero text, p_rol text,
 p_cedula text default null, p_especialidad text default null
) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 v_email text:=lower(trim(p_correo));
 v_user auth.users%rowtype;
 v_member public.membresias%rowtype;
begin
 if p_solicitud is null or p_actor is null or p_org is null or not exists (
  select 1 from public.membresias where usuario_id=p_actor
   and organizacion_id=p_org and activa and rol='admin'
 ) or exists (
  select 1 from public.membresias where usuario_id=p_actor
   and organizacion_id=p_org and rol='paciente'
 ) then raise exception 'Se requiere administración activa en esta organización.' using errcode='42501'; end if;
 if p_rol is null or p_rol not in ('medico','enfermeria') then
  raise exception 'Selecciona Médico o Enfermería.' using errcode='22023'; end if;
 if v_email is null or length(v_email)>254 or v_email !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
 or nullif(trim(p_nombre),'') is null or length(p_nombre)>160
 or nullif(trim(p_numero),'') is null or length(trim(p_numero))>30
 or length(coalesce(p_cedula,''))>30 or length(coalesce(p_especialidad,''))>120 then
  raise exception 'Revisa el nombre, correo, número de empleado y datos profesionales.' using errcode='22023'; end if;
 select * into v_user from auth.users where lower(email)=v_email limit 1;
 if v_user.id is not null then
  if v_user.raw_app_meta_data->>'criph_staff_request' is distinct from p_solicitud::text
   or v_user.raw_app_meta_data->>'criph_staff_org' is distinct from p_org::text
   or v_user.raw_app_meta_data->>'criph_staff_creator' is distinct from p_actor::text then
   raise exception 'Ya existe una cuenta con este correo. No se modificó su contraseña ni su rol.' using errcode='23505';
  end if;
  select * into v_member from public.membresias where usuario_id=v_user.id and organizacion_id=p_org;
  if v_member.id is not null then
   if v_member.rol<>p_rol or v_member.numero_empleado<>trim(p_numero) or not v_member.activa then
    raise exception 'Esta solicitud ya creó una cuenta. No se modificaron sus datos.' using errcode='23505'; end if;
   return jsonb_build_object('user_id',v_user.id,'complete',true,'email',v_email);
  end if;
 end if;
 if exists(select 1 from public.membresias where organizacion_id=p_org and numero_empleado=trim(p_numero)) then
  raise exception 'El número de empleado ya está registrado en esta organización.' using errcode='23505'; end if;
 return jsonb_build_object('user_id',v_user.id,'complete',false,'email',v_email);
end; $$;

create or replace function public.admin_finalizar_personal(
 p_solicitud uuid, p_actor uuid, p_org uuid, p_usuario uuid, p_correo text,
 p_nombre text, p_numero text, p_rol text,
 p_cedula text default null, p_especialidad text default null
) returns uuid language plpgsql security definer set search_path='' as $$
declare v_prepared jsonb; v_locked uuid;
begin
 -- Serialize retries of this newly provisioned account, without touching any
 -- pre-existing user's profile, credentials, or membership.
 select id into v_locked from auth.users where id=p_usuario for update;
 if v_locked is null then raise exception 'No se pudo confirmar la cuenta.'; end if;
 v_prepared:=public.admin_preparar_personal(p_solicitud,p_actor,p_org,p_correo,p_nombre,p_numero,p_rol,p_cedula,p_especialidad);
 if (v_prepared->>'user_id')::uuid is distinct from p_usuario then
  raise exception 'La cuenta no corresponde a esta solicitud.' using errcode='42501'; end if;
 if (v_prepared->>'complete')::boolean then return p_usuario; end if;
 insert into public.usuarios(id,nombre_completo,correo)
 values(p_usuario,trim(p_nombre),lower(trim(p_correo)))
 on conflict(id) do nothing;
 insert into public.membresias(usuario_id,organizacion_id,numero_empleado,rol,activa,cedula_profesional,especialidad)
 values(p_usuario,p_org,trim(p_numero),p_rol,true,nullif(trim(p_cedula),''),nullif(trim(p_especialidad),''));
 return p_usuario;
end; $$;

revoke all on function public.admin_preparar_personal(uuid,uuid,uuid,text,text,text,text,text,text),
 public.admin_finalizar_personal(uuid,uuid,uuid,uuid,text,text,text,text,text,text)
 from public,anon,authenticated;
grant execute on function public.admin_preparar_personal(uuid,uuid,uuid,text,text,text,text,text,text),
 public.admin_finalizar_personal(uuid,uuid,uuid,uuid,text,text,text,text,text,text)
 to service_role;
notify pgrst,'reload schema';
commit;
