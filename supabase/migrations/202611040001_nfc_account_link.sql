-- Vinculación inicial de una tarjeta a la cuenta autenticada.
-- No modifica contraseñas, roles, expedientes ni sesiones de otras aplicaciones.
begin;
create table if not exists public.nfc_tarjetas_cuenta (
  usuario_id uuid primary key references auth.users(id) on delete cascade,
  uid_hash bytea not null unique check (octet_length(uid_hash)=32),
  uid_final text not null check (uid_final ~ '^[0-9A-F]{4}$'),
  vinculada_en timestamptz not null default now()
);
alter table public.nfc_tarjetas_cuenta enable row level security;
revoke all on public.nfc_tarjetas_cuenta from public, anon, authenticated;

create or replace function public.nfc_mi_tarjeta()
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare v_card public.nfc_tarjetas_cuenta;
begin
  if auth.uid() is null or not exists(select 1 from public.membresias
      where usuario_id=auth.uid() and activa) then
    raise exception using errcode='42501',message='Se requiere una cuenta con acceso activo.';
  end if;
  select * into v_card from public.nfc_tarjetas_cuenta where usuario_id=auth.uid();
  return jsonb_build_object('vinculada',v_card.usuario_id is not null,
    'uid_final',v_card.uid_final,'vinculada_en',v_card.vinculada_en);
end $$;

create or replace function public.nfc_vincular_tarjeta(p_uid text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare v_uid text; v_hash bytea; v_existing bytea;
begin
  perform public.nfc_mi_tarjeta(); -- comprueba sesión y membresía activa
  if p_uid is null or length(p_uid)>128 then raise exception 'UID inválido.'; end if;
  v_uid:=regexp_replace(upper(p_uid),'[[:space:]:-]','','g');
  if v_uid !~ '^([0-9A-F]{2}){2,20}$' then raise exception 'UID inválido.'; end if;
  v_hash:=sha256(convert_to(v_uid,'UTF8'));
  -- La restricción única protege también dos registros simultáneos.
  begin
    insert into public.nfc_tarjetas_cuenta(usuario_id,uid_hash,uid_final)
      values(auth.uid(),v_hash,right(v_uid,4))
      on conflict(usuario_id) do nothing;
  exception when unique_violation then
    raise exception using errcode='23505',message='La tarjeta ya está vinculada a otra cuenta.';
  end;
  select uid_hash into v_existing from public.nfc_tarjetas_cuenta where usuario_id=auth.uid();
  if v_existing<>v_hash then
    raise exception using errcode='23505',message='Tu cuenta ya tiene una tarjeta vinculada. No se ha sustituido.';
  end if;
  return public.nfc_mi_tarjeta();
end $$;

create or replace function public.nfc_verificar_tarjeta(p_uid text)
returns boolean language plpgsql stable security definer set search_path='' as $$
declare v_uid text;
begin
  perform public.nfc_mi_tarjeta();
  if p_uid is null or length(p_uid)>128 then return false; end if;
  v_uid:=regexp_replace(upper(p_uid),'[[:space:]:-]','','g');
  if v_uid !~ '^([0-9A-F]{2}){2,20}$' then return false; end if;
  return exists(select 1 from public.nfc_tarjetas_cuenta
    where usuario_id=auth.uid() and uid_hash=sha256(convert_to(v_uid,'UTF8')));
end $$;

revoke all on function public.nfc_mi_tarjeta() from public,anon;
revoke all on function public.nfc_vincular_tarjeta(text) from public,anon;
revoke all on function public.nfc_verificar_tarjeta(text) from public,anon;
grant execute on function public.nfc_mi_tarjeta() to authenticated;
grant execute on function public.nfc_vincular_tarjeta(text) to authenticated;
grant execute on function public.nfc_verificar_tarjeta(text) to authenticated;
notify pgrst,'reload schema';
commit;
