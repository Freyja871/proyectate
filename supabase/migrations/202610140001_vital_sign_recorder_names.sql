-- Permite mostrar quién registró cada toma sin dar acceso general
-- a los perfiles de usuarios: solo nombres de miembros activos
-- que comparten organización con quien consulta.
create or replace function public.personal_nombres_por_ids(p_usuario_ids uuid[])
returns table (id uuid, nombre_completo text)
language sql
stable
security definer
set search_path = ''
as $$
  select u.id, nullif(trim(u.nombre_completo), '') as nombre_completo
  from public.usuarios as u
  where u.id = any(p_usuario_ids)
    and exists (
      select 1
      from public.membresias as m_consultante
      join public.membresias as m_personal
        on m_personal.organizacion_id = m_consultante.organizacion_id
       and m_personal.activa = true
      where m_consultante.usuario_id = (select auth.uid())
        and m_consultante.activa = true
        and m_personal.usuario_id = u.id
    );
$$;

revoke all on function public.personal_nombres_por_ids(uuid[]) from public;
grant execute on function public.personal_nombres_por_ids(uuid[]) to authenticated;
