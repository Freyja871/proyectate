begin;
alter table public.pacientes add column if not exists correo_contacto varchar(254);
create table if not exists public.portal_invitaciones (
  paciente_id uuid primary key references public.pacientes(id),
  organizacion_id uuid not null references public.organizaciones(id),
  correo text not null,
  usuario_id uuid references auth.users(id),
  invitado_por uuid not null references auth.users(id),
  creada_en timestamptz not null default now(),
  vence_en timestamptz not null default now()+interval '24 hours',
  ultimo_envio timestamptz,
  completada_en timestamptz
);
alter table public.portal_invitaciones add column if not exists clave_temporal_hash text;
create unique index if not exists portal_invitaciones_correo_pendiente
on public.portal_invitaciones(lower(correo)) where completada_en is null;
alter table public.portal_invitaciones enable row level security;
revoke all on public.portal_invitaciones from anon,authenticated;
grant all on public.portal_invitaciones to service_role;

create or replace function public.portal_puede_invitar(p_actor uuid,p_org uuid)
returns boolean language sql stable security definer set search_path='' as $$
select exists(select 1 from public.membresias
where usuario_id=p_actor and organizacion_id=p_org and activa and rol in ('admin','medico'))
and not exists(select 1 from public.membresias
where usuario_id=p_actor and organizacion_id=p_org and rol='paciente');
$$;
revoke all on function public.portal_puede_invitar(uuid,uuid) from public,anon,authenticated;
grant execute on function public.portal_puede_invitar(uuid,uuid) to service_role;

create or replace function public.portal_invitacion_estado(p_org uuid,p_paciente uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare r public.pacientes%rowtype; i public.portal_invitaciones%rowtype; a record;
begin
if not public.portal_puede_invitar(auth.uid(),p_org) then
raise exception 'Se requiere administración o medicina activa.' using errcode='42501'; end if;
select * into r from public.pacientes where id=p_paciente and organizacion_id=p_org and activo;
if not found then raise exception 'No se encontró el paciente.'; end if;
select * into i from public.portal_invitaciones where paciente_id=p_paciente;
select u.email into a from public.portal_paciente_accesos pa join auth.users u on u.id=pa.usuario_id
where pa.paciente_id=p_paciente and pa.organizacion_id=p_org;
return jsonb_build_object('correo',coalesce(a.email,i.correo,r.correo_contacto),
'activa',a.email is not null,'pendiente',i.paciente_id is not null and i.completada_en is null,
'vence_en',i.vence_en);
end; $$;
revoke all on function public.portal_invitacion_estado(uuid,uuid) from public,anon;
grant execute on function public.portal_invitacion_estado(uuid,uuid) to authenticated;

create or replace function public.portal_preparar_invitacion(p_actor uuid,p_org uuid,p_paciente uuid,p_correo text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare p public.pacientes%rowtype; i public.portal_invitaciones%rowtype; u record;
v_email text:=lower(trim(p_correo));
begin
if not public.portal_puede_invitar(p_actor,p_org) then
raise exception 'Se requiere administración o medicina activa.' using errcode='42501'; end if;
if v_email is null or length(v_email)>254 or v_email !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' then
raise exception 'Escribe un correo válido.'; end if;
select * into p from public.pacientes where id=p_paciente and organizacion_id=p_org and activo for update;
if not found then raise exception 'No se encontró el paciente.'; end if;
if exists(select 1 from public.portal_paciente_accesos where paciente_id=p_paciente and organizacion_id=p_org) then
raise exception 'El paciente ya tiene una cuenta vinculada. Revisa su acceso actual.'; end if;
select id,email_confirmed_at,raw_app_meta_data into u from auth.users where lower(email)=v_email;
if u.id is not null and (u.raw_app_meta_data->>'criph_provisioned_patient') is distinct from p_paciente::text then
raise exception 'Ya existe una cuenta con este correo. Administración puede vincularla con su contraseña actual.'; end if;
if exists(select 1 from public.membresias where usuario_id=u.id and activa and rol<>'paciente') then
raise exception 'El correo pertenece al personal. Utiliza una cuenta de paciente.'; end if;
if exists(select 1 from public.portal_paciente_accesos where usuario_id=u.id and organizacion_id=p_org and paciente_id<>p_paciente) then
raise exception 'El correo ya está vinculado a otro expediente.'; end if;
if exists(select 1 from public.membresias where usuario_id=u.id and activa) then
raise exception 'Esta cuenta ya tiene acceso. Administración puede vincular la cuenta existente.'; end if;
select * into i from public.portal_invitaciones where paciente_id=p_paciente for update;
if i.completada_en is not null then
raise exception 'La cuenta ya fue activada. Utiliza la vinculación de cuentas existentes.'; end if;
if i.ultimo_envio>now()-interval '60 seconds' then
raise exception 'Espera un minuto antes de reenviar la invitación.'; end if;
if i.paciente_id is not null and i.correo<>v_email and i.completada_en is null then
raise exception 'Ya existe una invitación para otro correo. Contacta a administración.'; end if;
insert into public.portal_invitaciones(paciente_id,organizacion_id,correo,usuario_id,invitado_por,ultimo_envio)
values(p_paciente,p_org,v_email,u.id,p_actor,now())
on conflict(paciente_id) do update set usuario_id=excluded.usuario_id,
invitado_por=excluded.invitado_por,vence_en=now()+interval '24 hours',ultimo_envio=now();
update public.pacientes set correo_contacto=v_email where id=p_paciente;
return jsonb_build_object('email',v_email,'user_id',u.id,'existing',u.email_confirmed_at is not null);
end; $$;
revoke all on function public.portal_preparar_invitacion(uuid,uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.portal_preparar_invitacion(uuid,uuid,uuid,text) to service_role;

drop function if exists public.portal_asignar_invitacion(uuid,uuid);
create or replace function public.portal_asignar_invitacion(p_paciente uuid,p_usuario uuid,p_digest text)
returns void language plpgsql security definer set search_path='' as $$
begin
update public.portal_invitaciones i set usuario_id=p_usuario,clave_temporal_hash=p_digest
where i.paciente_id=p_paciente and i.completada_en is null
and exists(select 1 from auth.users u where u.id=p_usuario and lower(u.email)=i.correo);
if not found then raise exception 'La cuenta no corresponde a la invitación.'; end if;
end; $$;
revoke all on function public.portal_asignar_invitacion(uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.portal_asignar_invitacion(uuid,uuid,text) to service_role;

create or replace function public.portal_finalizar_invitacion(p_usuario uuid)
returns uuid language plpgsql security definer set search_path='' as $$
declare i public.portal_invitaciones%rowtype; p public.pacientes%rowtype; m public.membresias%rowtype;
begin
select * into i from public.portal_invitaciones where usuario_id=p_usuario and completada_en is null for update;
if not found then raise exception 'No hay una invitación pendiente.'; end if;
if i.vence_en<=now() then raise exception 'La invitación venció. Solicita otra.'; end if;
if not exists(select 1 from auth.users where id=p_usuario and lower(email)=i.correo and email_confirmed_at is not null) then
raise exception 'Confirma el correo de la invitación.'; end if;
if not public.portal_puede_invitar(i.invitado_por,i.organizacion_id) then
raise exception 'La invitación requiere autorización del personal.'; end if;
select * into p from public.pacientes where id=i.paciente_id and organizacion_id=i.organizacion_id and activo for update;
if not found then raise exception 'El expediente ya no está activo.'; end if;
if exists(select 1 from public.membresias where usuario_id=p_usuario and activa and rol<>'paciente') then
raise exception 'Esta cuenta pertenece al personal.'; end if;
if exists(select 1 from public.portal_paciente_accesos where organizacion_id=i.organizacion_id
and ((paciente_id=i.paciente_id and usuario_id<>p_usuario) or (usuario_id=p_usuario and paciente_id<>i.paciente_id))) then
raise exception 'La cuenta o el expediente ya tienen otra vinculación.'; end if;
insert into public.usuarios(id,nombre_completo,correo)
values(p_usuario,trim(concat_ws(' ',p.nombre,p.apellidos)),i.correo) on conflict(id) do nothing;
select * into m from public.membresias where usuario_id=p_usuario and organizacion_id=i.organizacion_id for update;
if found then
if m.rol<>'paciente' then raise exception 'Esta membresía pertenece al personal.'; end if;
update public.membresias set activa=true where id=m.id;
else
insert into public.membresias(usuario_id,organizacion_id,numero_empleado,rol,activa)
values(p_usuario,i.organizacion_id,'P'||substr(replace(p_usuario::text,'-',''),1,18),'paciente',true);
end if;
insert into public.portal_paciente_accesos(organizacion_id,paciente_id,usuario_id,vinculado_por)
values(i.organizacion_id,i.paciente_id,p_usuario,i.invitado_por)
on conflict(organizacion_id,paciente_id) do nothing;
update public.portal_invitaciones set completada_en=now(),clave_temporal_hash=null where paciente_id=i.paciente_id;
return i.paciente_id;
end; $$;
revoke all on function public.portal_finalizar_invitacion(uuid) from public,anon,authenticated;
grant execute on function public.portal_finalizar_invitacion(uuid) to service_role;

create or replace function public.admin_guardar_paciente_con_correo(
p_organizacion_id uuid,p_paciente_id uuid,p_curp text,p_nombre text,p_apellidos text,
p_fecha_nacimiento date,p_sexo_biologico text,p_tipo_sangre text,p_alergias jsonb,
p_contacto_nombre text,p_contacto_parentesco text,p_contacto_telefono text,p_correo text)
returns uuid language plpgsql security definer set search_path='' as $$
declare saved uuid; email text:=nullif(lower(trim(p_correo)),'');
begin
if email is not null and (length(email)>254 or email !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$') then
raise exception 'Escribe un correo válido.'; end if;
saved:=public.admin_guardar_paciente_panel1(p_organizacion_id,p_paciente_id,p_curp,p_nombre,p_apellidos,
p_fecha_nacimiento,p_sexo_biologico,p_tipo_sangre,p_alergias,p_contacto_nombre,p_contacto_parentesco,p_contacto_telefono);
update public.pacientes set correo_contacto=email where id=saved and organizacion_id=p_organizacion_id;
return saved;
end; $$;
revoke all on function public.admin_guardar_paciente_con_correo(uuid,uuid,text,text,text,date,text,text,jsonb,text,text,text,text) from public,anon;
grant execute on function public.admin_guardar_paciente_con_correo(uuid,uuid,text,text,text,date,text,text,jsonb,text,text,text,text) to authenticated;


create or replace function public.portal_activacion_pendiente()
returns boolean language sql stable security definer set search_path='' as $$
select exists(select 1 from public.portal_invitaciones
where usuario_id=auth.uid() and completada_en is null);
$$;
revoke all on function public.portal_activacion_pendiente() from public,anon;
grant execute on function public.portal_activacion_pendiente() to authenticated;
notify pgrst,'reload schema';
commit;
