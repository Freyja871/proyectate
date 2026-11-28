-- A read-only directory scoped to the requesting administrator's organization.
begin;
create or replace function public.admin_listar_perfiles(
 p_org uuid,p_busqueda text default '',p_rol text default null,
 p_activa boolean default null,p_limite integer default 50,p_desde integer default 0
) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare v_query text:=lower(trim(coalesce(p_busqueda,''))); v_role text:=nullif(trim(p_rol),'');
begin
 if auth.uid() is null or p_org is null or not exists(
  select 1 from public.membresias where usuario_id=auth.uid() and organizacion_id=p_org and rol='admin' and activa
 ) or exists(
  select 1 from public.membresias where usuario_id=auth.uid() and organizacion_id=p_org and rol='paciente'
 ) then raise exception 'Se requiere administración activa en esta organización.' using errcode='42501'; end if;
 if length(v_query)>200 then raise exception 'La búsqueda debe tener como máximo 200 caracteres.' using errcode='22023'; end if;
 return (
  with patient_profiles as (
   select 'paciente:'||p.id::text as perfil_id,p.id as paciente_id,
    coalesce(pa.usuario_id,inv.usuario_id,p.usuario_paciente_id) as usuario_id,
    trim(concat_ws(' ',p.nombre,p.apellidos)) as nombre_completo,
    coalesce(au.email,u.correo,inv.correo,p.correo_contacto,'')::text as correo,
    'paciente'::text as rol,coalesce(m.numero_empleado,'')::text as numero_empleado,
    ''::text as cedula_profesional,''::text as especialidad,
    (p.activo and coalesce(m.activa,true)) as activa,
    (au.id is not null) as tiene_cuenta,
    (inv.usuario_id is not null and inv.completada_en is null) as cuenta_pendiente,
    coalesce(p.curp,'')::text as curp,p.fecha_nacimiento,p.tipo_sangre::text
   from public.pacientes p
   left join public.portal_paciente_accesos pa on pa.paciente_id=p.id and pa.organizacion_id=p_org
   left join public.portal_invitaciones inv on inv.paciente_id=p.id and inv.organizacion_id=p_org
   left join auth.users au on au.id=coalesce(pa.usuario_id,inv.usuario_id,p.usuario_paciente_id)
   left join public.usuarios u on u.id=au.id
   left join public.membresias m on m.usuario_id=au.id and m.organizacion_id=p_org and m.rol='paciente'
   where p.organizacion_id=p_org
  ), membership_profiles as (
   select 'membresia:'||m.id::text as perfil_id,null::uuid as paciente_id,m.usuario_id,
    u.nombre_completo::text,coalesce(au.email,u.correo,'')::text as correo,m.rol,
    m.numero_empleado::text,coalesce(m.cedula_profesional,'')::text as cedula_profesional,
    coalesce(m.especialidad,'')::text as especialidad,m.activa,(au.id is not null) as tiene_cuenta,
    false as cuenta_pendiente,''::text as curp,null::date as fecha_nacimiento,null::text as tipo_sangre
   from public.membresias m join public.usuarios u on u.id=m.usuario_id
   left join auth.users au on au.id=m.usuario_id
   where m.organizacion_id=p_org and (
    m.rol<>'paciente' or not exists(select 1 from patient_profiles pp where pp.usuario_id=m.usuario_id)
   )
  ), all_profiles as (
   select * from patient_profiles union all select * from membership_profiles
  ), matching as (
   select * from all_profiles ap
   where (v_role is null or ap.rol=v_role)
    and (p_activa is null or ap.activa=p_activa)
    and not exists(
     select 1 from regexp_split_to_table(v_query,'\s+') term
     where term<>'' and position(term in lower(concat_ws(' ',ap.nombre_completo,ap.correo,ap.curp,ap.numero_empleado,ap.cedula_profesional,ap.especialidad)))=0
    )
  )
  select jsonb_build_object('total',(select count(*) from matching),'items',coalesce((
   select jsonb_agg(to_jsonb(page)) from (
    select * from matching order by lower(nombre_completo),rol,perfil_id
    limit least(greatest(coalesce(p_limite,50),1),100) offset greatest(coalesce(p_desde,0),0)
   ) page
  ),'[]'::jsonb))
 );
end; $$;
revoke all on function public.admin_listar_perfiles(uuid,text,text,boolean,integer,integer) from public,anon;
grant execute on function public.admin_listar_perfiles(uuid,text,text,boolean,integer,integer) to authenticated;
notify pgrst,'reload schema';
commit;
