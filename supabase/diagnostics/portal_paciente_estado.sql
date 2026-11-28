-- Solo lectura. Ejecutar desde el SQL Editor de Supabase.
select
  to_regclass('public.portal_paciente_accesos') is not null as tabla_vinculos_instalada,
  to_regprocedure('public.paciente_leer_portal(uuid)') is not null as lectura_instalada,
  to_regprocedure('public.admin_consultar_acceso_paciente(uuid,uuid)') is not null as consulta_admin_instalada,
  to_regprocedure('public.admin_vincular_acceso_paciente(uuid,uuid,text,text)') is not null as vinculacion_instalada,
  to_regprocedure('public.admin_desvincular_acceso_paciente(uuid,uuid)') is not null as desvinculacion_instalada;

-- Ejecutar esta segunda consulta después de instalar la migración.
select a.organizacion_id, a.paciente_id, p.curp,
  trim(concat_ws(' ', p.nombre, p.apellidos)) as paciente,
  u.email as correo_cuenta,
  exists (select 1 from public.membresias m where m.usuario_id = a.usuario_id
    and m.organizacion_id = a.organizacion_id and m.rol = 'paciente' and m.activa = true)
    as membresia_paciente_activa
from public.portal_paciente_accesos a
join public.pacientes p on p.id = a.paciente_id and p.organizacion_id = a.organizacion_id
join auth.users u on u.id = a.usuario_id
order by a.organizacion_id, paciente;
