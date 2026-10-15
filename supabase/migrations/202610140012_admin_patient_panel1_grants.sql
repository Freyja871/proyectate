-- Corrige los privilegios PostgreSQL que PostgREST requiere para el panel
-- administrativo de pacientes. Las políticas RLS de la migración 011
-- continúan determinando qué administradores pueden consultar o modificar.
begin;

grant usage on schema public to authenticated;

grant select, insert, update, delete
  on public.pacientes,
     public.alergias_pacientes,
     public.contactos_emergencia
  to authenticated;

grant execute on function public.admin_guardar_paciente_panel1(
  uuid, uuid, text, text, text, date, text, text, jsonb, text, text, text
) to authenticated;

notify pgrst, 'reload schema';

commit;
