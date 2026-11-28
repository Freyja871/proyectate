begin;
create table if not exists public.nfc_cambios_autorizados(
 id uuid primary key default gen_random_uuid(),
 usuario_id uuid not null references auth.users(id),
 organizacion_id uuid not null references public.organizaciones(id),
 paciente_id uuid not null references public.pacientes(id),
 autorizado_por uuid not null references auth.users(id),
 vence_en timestamptz not null default now()+interval '10 minutes',
 completado_en timestamptz,
 nueva_hash bytea,
 cancelado boolean not null default false
);
alter table public.nfc_cambios_autorizados enable row level security;
revoke all on public.nfc_cambios_autorizados from public,anon,authenticated;
create or replace function public.admin_autorizar_cambio_nfc(p_org uuid,p_paciente uuid,p_correo text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare target uuid; request_id uuid; deadline timestamptz;
begin
if not exists(select 1 from public.membresias where usuario_id=auth.uid() and organizacion_id=p_org and activa and rol='admin') or exists(select 1 from public.membresias where usuario_id=auth.uid() and organizacion_id=p_org and rol='paciente') then
raise exception 'Solo administración puede autorizar el cambio.' using errcode='42501'; end if;
select pa.usuario_id into target from public.portal_paciente_accesos pa
join auth.users u on u.id=pa.usuario_id join public.pacientes p on p.id=pa.paciente_id
where pa.organizacion_id=p_org and pa.paciente_id=p_paciente and p.activo
and lower(u.email)=lower(trim(p_correo));
if target is null or not public.nfc_usuario_permitido(target) then raise exception 'El correo no corresponde a una cuenta activa de este paciente.'; end if;
perform 1 from public.nfc_tarjetas_cuenta where usuario_id=target for update;
if not found then raise exception 'El paciente todavía no tiene una tarjeta vinculada.'; end if;
update public.nfc_cambios_autorizados set cancelado=true where usuario_id=target and completado_en is null;
insert into public.nfc_cambios_autorizados(usuario_id,organizacion_id,paciente_id,autorizado_por)
values(target,p_org,p_paciente,auth.uid()) returning id,vence_en into request_id,deadline;
return jsonb_build_object('id',request_id,'vence_en',deadline);
end; $$;
create or replace function public.nfc_cambio_pendiente()
returns jsonb language sql stable security definer set search_path='' as $$
select jsonb_build_object('id',id,'vence_en',vence_en) from public.nfc_cambios_autorizados
where usuario_id=auth.uid() and not cancelado and completado_en is null and vence_en>now()
and public.nfc_usuario_permitido(auth.uid()) order by vence_en desc limit 1;
$$;
create or replace function public.nfc_sustituir_tarjeta(p_solicitud uuid,p_anterior text,p_nueva text)
returns boolean language plpgsql security definer set search_path='' as $$
declare r public.nfc_cambios_autorizados%rowtype; old_hash bytea;
old_uid text:=regexp_replace(upper(p_anterior),'[[:space:]:-]','','g');
new_uid text:=regexp_replace(upper(p_nueva),'[[:space:]:-]','','g');
begin
if not public.nfc_usuario_permitido(auth.uid()) then raise exception 'Se requiere una cuenta activa de paciente.' using errcode='42501'; end if;
if p_anterior is null or p_nueva is null or length(p_anterior)>128 or length(p_nueva)>128
or old_uid !~ '^([0-9A-F]{2}){2,20}$' or new_uid !~ '^([0-9A-F]{2}){2,20}$' then
raise exception 'Lectura de tarjeta inválida.'; end if;
select uid_hash into old_hash from public.nfc_tarjetas_cuenta where usuario_id=auth.uid() for update;
select * into r from public.nfc_cambios_autorizados where id=p_solicitud and usuario_id=auth.uid() for update;
if found and r.completado_en is not null and r.nueva_hash=sha256(convert_to(new_uid,'UTF8')) and old_hash=r.nueva_hash then return true; end if;
if r.id is null or r.cancelado or r.completado_en is not null or r.vence_en<=now() then raise exception 'La autorización venció o ya fue utilizada. Solicita otra a administración.'; end if;
if not exists(select 1 from public.membresias where usuario_id=r.autorizado_por and organizacion_id=r.organizacion_id and rol='admin' and activa)
or not exists(select 1 from public.portal_paciente_accesos where usuario_id=auth.uid() and paciente_id=r.paciente_id and organizacion_id=r.organizacion_id)
or not exists(select 1 from public.pacientes where id=r.paciente_id and organizacion_id=r.organizacion_id and activo)
or exists(select 1 from public.membresias where usuario_id=r.autorizado_por and organizacion_id=r.organizacion_id and rol='paciente') then
raise exception 'La autorización ya no está activa.'; end if;
select uid_hash into old_hash from public.nfc_tarjetas_cuenta where usuario_id=auth.uid() for update;
if old_hash is null or old_hash<>sha256(convert_to(old_uid,'UTF8')) then raise exception 'La tarjeta anterior no corresponde a tu cuenta.'; end if;
if old_uid=new_uid then raise exception 'Acerca una tarjeta diferente de la anterior.'; end if;
update public.nfc_tarjetas_cuenta set uid_hash=sha256(convert_to(new_uid,'UTF8')),uid_final=right(new_uid,4),vinculada_en=now()
where usuario_id=auth.uid();
update public.nfc_cambios_autorizados set completado_en=now(),nueva_hash=sha256(convert_to(new_uid,'UTF8')) where id=r.id;
update public.nfc_solicitudes_acceso set estado='cancelada'
where usuario_id=auth.uid() and estado in ('pendiente','aprobada');
update public.nfc_cambios_autorizados set cancelado=true where usuario_id=auth.uid() and id<>r.id and completado_en is null;
return true;
end; $$;
revoke all on function public.admin_autorizar_cambio_nfc(uuid,uuid,text),public.nfc_cambio_pendiente(),public.nfc_sustituir_tarjeta(uuid,text,text) from public,anon;
grant execute on function public.admin_autorizar_cambio_nfc(uuid,uuid,text),public.nfc_cambio_pendiente(),public.nfc_sustituir_tarjeta(uuid,text,text) to authenticated;

do $migration$
declare definition text;
begin
 select pg_get_functiondef(oid) into strict definition from pg_proc
 where pronamespace='public'::regnamespace and proname='admin_guardar_paciente_panel1';
 if position('m.rol = ''admin''' in definition)=0 then raise exception 'Revisar permisos vigentes antes de migrar'; end if;
 definition:=replace(definition,'m.rol = ''admin''', '(m.rol = ''admin'' or (m.rol = ''medico'' and p_paciente_id is null))');
 definition:=replace(definition,'Solo administración puede registrar o editar datos del Panel 1','Administración puede editar; médicos activos pueden registrar pacientes nuevos');
 execute definition;
end; $migration$;

notify pgrst,'reload schema';
commit;
