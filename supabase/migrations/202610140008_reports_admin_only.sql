-- Restringe los reportes agregados al rol de administración.
-- Esta migración vuelve a aplicar la función para proyectos que ya ejecutaron 007.
begin;

create or replace function public.reporte_atencion_organizacion(
  p_organizacion_id uuid,
  p_desde timestamptz,
  p_hasta timestamptz,
  p_medico_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  report jsonb;
begin
  if auth.uid() is null then
    raise exception 'Inicia sesión para consultar reportes';
  end if;
  if p_desde is null or p_hasta is null or p_desde >= p_hasta then
    raise exception 'El periodo del reporte no es válido';
  end if;
  if not exists (
    select 1 from public.membresias m
    where m.usuario_id = (select auth.uid())
      and m.organizacion_id = p_organizacion_id
      and m.activa = true
      and m.rol = 'admin'
  ) then
    raise exception 'No tienes acceso a los reportes de esta organización';
  end if;

  with appointments as (
    select
      coalesce(a.medico_id, a.creada_por) as doctor_id,
      a.estado
    from public.agenda_citas a
    where a.organizacion_id = p_organizacion_id
      and a.programada_en >= p_desde
      and a.programada_en < p_hasta
      and (p_medico_id is null or coalesce(a.medico_id, a.creada_por) = p_medico_id)
  ),
  totals as (
    select
      count(*)::integer as total_appointments,
      count(*) filter (where estado = 'atendida')::integer as attended,
      count(*) filter (where estado = 'cancelada')::integer as cancelled
    from appointments
  ),
  workload as (
    select
      doctor_id,
      count(*)::integer as total,
      count(*) filter (where estado = 'atendida')::integer as attended,
      count(*) filter (where estado = 'cancelada')::integer as cancelled
    from appointments
    where doctor_id is not null
    group by doctor_id
  ),
  new_patients as (
    select count(distinct current_change.registro_id)::integer as total
    from public.registro_cambios current_change
    where current_change.organizacion_id = p_organizacion_id
      and current_change.tabla = 'pacientes'
      and current_change.accion = 'INSERT'
      and current_change.cambiado_en >= p_desde
      and current_change.cambiado_en < p_hasta
      and not exists (
        select 1 from public.registro_cambios earlier_change
        where earlier_change.organizacion_id = current_change.organizacion_id
          and earlier_change.tabla = 'pacientes'
          and earlier_change.registro_id = current_change.registro_id
          and earlier_change.accion = 'INSERT'
          and earlier_change.cambiado_en < current_change.cambiado_en
      )
  )
  select jsonb_build_object(
    'total_citas', totals.total_appointments,
    'atendidas', totals.attended,
    'canceladas', totals.cancelled,
    'pacientes_nuevos', new_patients.total,
    'carga_por_medico', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'medico_id', workload.doctor_id,
          'total', workload.total,
          'atendidas', workload.attended,
          'canceladas', workload.cancelled
        ) order by workload.total desc, workload.doctor_id
      )
      from workload
    ), '[]'::jsonb)
  ) into report
  from totals cross join new_patients;

  return report;
end;
$$;

revoke all on function public.reporte_atencion_organizacion(uuid, timestamptz, timestamptz, uuid)
  from public, anon;
grant execute on function public.reporte_atencion_organizacion(uuid, timestamptz, timestamptz, uuid)
  to authenticated;

commit;
