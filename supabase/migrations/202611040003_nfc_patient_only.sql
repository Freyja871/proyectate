-- NFC únicamente para cuentas de pacientes. Conserva tarjetas y datos existentes.
begin;
create or replace function public.nfc_usuario_permitido(p_usuario uuid)
returns boolean language sql stable security definer set search_path='' as $$
 select p_usuario is not null
 and exists(select 1 from public.membresias where usuario_id=p_usuario and activa and rol='paciente')
 and not exists(select 1 from public.membresias where usuario_id=p_usuario and activa and rol is distinct from 'paciente');
$$;
revoke all on function public.nfc_usuario_permitido(uuid) from public,anon,authenticated;
grant execute on function public.nfc_usuario_permitido(uuid) to service_role;

create or replace function public.nfc_acceso_disponible()
returns boolean language sql stable security definer set search_path='' as $$
 select public.nfc_usuario_permitido(auth.uid());
$$;
revoke all on function public.nfc_acceso_disponible() from public,anon;
grant execute on function public.nfc_acceso_disponible() to authenticated;

create or replace function public.nfc_mi_tarjeta()
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare v_card public.nfc_tarjetas_cuenta;
begin
  if not public.nfc_usuario_permitido(auth.uid()) then
    raise exception using errcode='42501',message='NFC está disponible únicamente para pacientes. El personal debe ingresar con correo y contraseña.';
  end if;
  select * into v_card from public.nfc_tarjetas_cuenta where usuario_id=auth.uid();
  return jsonb_build_object('vinculada',v_card.usuario_id is not null,
    'uid_final',v_card.uid_final,'vinculada_en',v_card.vinculada_en);
end $$;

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
   and public.nfc_usuario_permitido(u.id)
   and exists(select 1 from public.nfc_tarjetas_cuenta t where t.usuario_id=u.id) limit 1;
 -- No revela si el correo existe. Solo la cuenta autenticada recibe la solicitud.
 v_codigo:=upper(substr(replace(gen_random_uuid()::text,'-',''),1,8));
 insert into public.nfc_solicitudes_acceso(usuario_id,destino_hash,secreto_hash,codigo)
 values(v_usuario,v_destino,sha256(convert_to(p_secreto,'UTF8')),v_codigo) returning id,vence_en into v_id,v_vence;
 delete from public.nfc_solicitudes_acceso where vence_en<now()-interval '1 day';
 return jsonb_build_object('id',v_id,'codigo',v_codigo,'vence_en',v_vence);
end $$;

create or replace function public.nfc_pc_consumir(p_id uuid,p_secreto text)
returns uuid language plpgsql security definer set search_path='' as $$
declare v_usuario uuid;
begin
 update public.nfc_solicitudes_acceso s set estado='consumida' where s.id=p_id
 and s.secreto_hash=sha256(convert_to(p_secreto,'UTF8')) and s.estado='aprobada' and s.vence_en>now()
 and public.nfc_usuario_permitido(s.usuario_id)
 and exists(select 1 from public.nfc_tarjetas_cuenta t where t.usuario_id=s.usuario_id)
 returning usuario_id into v_usuario;
 if v_usuario is null then raise exception 'La solicitud no está autorizada o ya venció.'; end if;
 return v_usuario;
end $$;

-- Invalida solicitudes previas del personal, incluso si estaban aprobadas.
update public.nfc_solicitudes_acceso set estado='cancelada'
 where estado in ('pendiente','aprobada') and not public.nfc_usuario_permitido(usuario_id);
notify pgrst,'reload schema';
commit;
