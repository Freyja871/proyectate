-- Solo lectura. Ejecutar en SQL Editor; no muestra hashes ni tokens.
-- Reproduce los filtros con los que Supabase Auth busca una cuenta por correo.
-- Fuente: https://github.com/supabase/auth/blob/master/internal/models/user.go
select
  email,
  instance_id,
  aud,
  role,
  is_sso_user,
  deleted_at is not null as eliminada,
  coalesce(
    instance_id = '00000000-0000-0000-0000-000000000000'::uuid
    and aud = 'authenticated'
    and is_sso_user = false,
    false
  ) as encontrada_por_login_email,
  case
    when instance_id is distinct from
      '00000000-0000-0000-0000-000000000000'::uuid
      then 'Revisar instance_id'
    when aud is distinct from 'authenticated'
      then 'Revisar aud'
    when is_sso_user is null
      then 'is_sso_user NULL: Auth excluye esta cuenta del login por correo'
    when is_sso_user = true
      then 'Cuenta SSO: el login con contraseña no la selecciona'
    when deleted_at is not null
      then 'Cuenta marcada como eliminada'
    else 'La búsqueda por correo no excluye esta cuenta'
  end as resultado
from auth.users
where lower(email) = 'aswattsonp@gmail.com';
