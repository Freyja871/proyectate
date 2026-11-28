begin;
create table if not exists public.nfc_solicitudes_acceso (
 id uuid primary key default gen_random_uuid(), usuario_id uuid references auth.users(id) on delete cascade,
 destino_hash bytea not null, secreto_hash bytea not null, codigo text not null,
 estado text not null default 'pendiente' check(estado in ('pendiente','aprobada','consumida','cancelada')),
 creada_en timestamptz not null default now(), vence_en timestamptz not null default now()+interval '2 minutes',
 vista_en timestamptz
);
create index if not exists nfc_solicitudes_usuario on public.nfc_solicitudes_acceso(usuario_id,creada_en desc);
create index if not exists nfc_solicitudes_destino on public.nfc_solicitudes_acceso(destino_hash,creada_en desc);
alter table public.nfc_solicitudes_acceso enable row level security;
revoke all on public.nfc_solicitudes_acceso from public,anon,authenticated;

create or replace function public.nfc_pc_crear(p_email text,p_secreto text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare v_usuario uuid; v_destino bytea; v_id uuid; v_codigo text; v_vence timestamptz;
begin
 if length(p_email)>254 or p_email not like '%@%' or p_secreto !~ '^[0-9a-f]{64}$' or p_secreto is null then raise exception 'Solicitud inválida.'; end if;
 v_destino:=sha256(convert_to(lower(trim(p_email)),'UTF8'));
 perform pg_advisory_xact_lock(hashtextextended(encode(v_destino,'hex'),0));
 if (select count(*) from public.nfc_solicitudes_acceso where destino_hash=v_destino and creada_en>now()-interval '5 minutes')>=10 then
   raise exception 'Demasiados intentos. Espera unos minutos.';
 end if;
 select u.id into v_usuario from auth.users u where lower(u.email)=lower(trim(p_email))
   and exists(select 1 from public.membresias m where m.usuario_id=u.id and m.activa)
   and exists(select 1 from public.nfc_tarjetas_cuenta t where t.usuario_id=u.id) limit 1;
 -- No revela si el correo existe. Solo la cuenta autenticada recibe la solicitud.
 v_codigo:=upper(substr(replace(gen_random_uuid()::text,'-',''),1,8));
 insert into public.nfc_solicitudes_acceso(usuario_id,destino_hash,secreto_hash,codigo)
 values(v_usuario,v_destino,sha256(convert_to(p_secreto,'UTF8')),v_codigo) returning id,vence_en into v_id,v_vence;
 delete from public.nfc_solicitudes_acceso where vence_en<now()-interval '1 day';
 return jsonb_build_object('id',v_id,'codigo',v_codigo,'vence_en',v_vence);
end $$;

create or replace function public.nfc_pc_estado(p_id uuid,p_secreto text)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare v public.nfc_solicitudes_acceso;
begin
 select * into v from public.nfc_solicitudes_acceso where id=p_id and secreto_hash=sha256(convert_to(p_secreto,'UTF8'));
 if v.id is null then raise exception 'Solicitud inválida.'; end if;
 return jsonb_build_object('estado',case when v.vence_en<now() then 'vencida' else v.estado end,'celular_abierto',v.vista_en>now()-interval '10 seconds','codigo',v.codigo);
end $$;

create or replace function public.nfc_pc_cancelar(p_id uuid,p_secreto text)
returns void language sql security definer set search_path='' as $$
 update public.nfc_solicitudes_acceso set estado='cancelada' where id=p_id
 and secreto_hash=sha256(convert_to(p_secreto,'UTF8')) and estado in ('pendiente','aprobada');
$$;

create or replace function public.nfc_pc_consumir(p_id uuid,p_secreto text)
returns uuid language plpgsql security definer set search_path='' as $$
declare v_usuario uuid;
begin
 update public.nfc_solicitudes_acceso s set estado='consumida' where s.id=p_id
 and s.secreto_hash=sha256(convert_to(p_secreto,'UTF8')) and s.estado='aprobada' and s.vence_en>now()
 and exists(select 1 from public.membresias m where m.usuario_id=s.usuario_id and m.activa)
 and exists(select 1 from public.nfc_tarjetas_cuenta t where t.usuario_id=s.usuario_id)
 returning usuario_id into v_usuario;
 if v_usuario is null then raise exception 'La solicitud no está autorizada o ya venció.'; end if;
 return v_usuario;
end $$;

create or replace function public.nfc_movil_pendiente()
returns jsonb language plpgsql security definer set search_path='' as $$
declare v public.nfc_solicitudes_acceso;
begin
 perform public.nfc_mi_tarjeta();
 select * into v from public.nfc_solicitudes_acceso where usuario_id=auth.uid() and estado='pendiente' and vence_en>now() order by creada_en desc limit 1;
 if v.id is null then return '{}'::jsonb; end if;
 update public.nfc_solicitudes_acceso set vista_en=now() where id=v.id;
 return jsonb_build_object('id',v.id,'codigo',v.codigo,'vence_en',v.vence_en);
end $$;

create or replace function public.nfc_movil_aprobar(p_id uuid,p_uid text)
returns boolean language plpgsql security definer set search_path='' as $$
begin
 if not public.nfc_verificar_tarjeta(p_uid) then raise exception 'La tarjeta no corresponde a tu cuenta.'; end if;
 update public.nfc_solicitudes_acceso set estado='aprobada' where id=p_id and usuario_id=auth.uid() and estado='pendiente' and vence_en>now();
 if not found then raise exception 'La solicitud ya terminó. Inicia un nuevo intento en la PC.'; end if;
 return true;
end $$;

create or replace function public.nfc_movil_rechazar(p_id uuid)
returns void language plpgsql security definer set search_path='' as $$
begin
 perform public.nfc_mi_tarjeta();
 update public.nfc_solicitudes_acceso set estado='cancelada' where id=p_id and usuario_id=auth.uid() and estado='pendiente';
end $$;

revoke all on function public.nfc_pc_crear(text,text), public.nfc_pc_estado(uuid,text),public.nfc_pc_cancelar(uuid,text),public.nfc_pc_consumir(uuid,text) from public,anon,authenticated;
grant execute on function public.nfc_pc_crear(text,text), public.nfc_pc_estado(uuid,text),public.nfc_pc_cancelar(uuid,text),public.nfc_pc_consumir(uuid,text) to service_role;
revoke all on function public.nfc_movil_pendiente(),public.nfc_movil_aprobar(uuid,text),public.nfc_movil_rechazar(uuid) from public,anon;
grant execute on function public.nfc_movil_pendiente(),public.nfc_movil_aprobar(uuid,text),public.nfc_movil_rechazar(uuid) to authenticated;
notify pgrst,'reload schema';
commit;
