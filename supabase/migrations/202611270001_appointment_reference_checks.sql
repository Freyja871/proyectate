-- Validate appointment references without depending on the caller's SELECT
-- visibility of another doctor's membership. No appointment data is changed.
begin;

create or replace function public.agenda_referencias_validas(
  p_organizacion_id uuid,
  p_medico_id uuid,
  p_paciente_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select auth.uid() is not null
    and not public.portal_es_paciente_en(p_organizacion_id)
    and exists (
      select 1 from public.membresias actor
      where actor.usuario_id = (select auth.uid())
        and actor.organizacion_id = p_organizacion_id
        and actor.activa = true
        and actor.rol in ('medico', 'enfermeria')
    )
    and exists (
      select 1 from public.membresias medico
      where medico.usuario_id = p_medico_id
        and medico.organizacion_id = p_organizacion_id
        and medico.activa = true
        and medico.rol = 'medico'
    )
    and exists (
      select 1 from public.pacientes paciente
      where paciente.id = p_paciente_id
        and paciente.organizacion_id = p_organizacion_id
        and paciente.activo = true
    );
$$;

revoke all on function public.agenda_referencias_validas(uuid,uuid,uuid)
  from public, anon;
grant execute on function public.agenda_referencias_validas(uuid,uuid,uuid)
  to authenticated;

-- Keep the previous actors, author attribution and organization restrictions.
-- portal_paciente_solo_rpc remains a separate RESTRICTIVE policy, unchanged.
drop policy if exists agenda_citas_insert_personal_activo
  on public.agenda_citas;
create policy agenda_citas_insert_personal_activo
  on public.agenda_citas for insert to authenticated
  with check (
    creada_por = (select auth.uid())
    and public.agenda_referencias_validas(organizacion_id, medico_id, paciente_id)
  );

drop policy if exists agenda_citas_update_personal_activo
  on public.agenda_citas;
create policy agenda_citas_update_personal_activo
  on public.agenda_citas for update to authenticated
  using (exists (
    select 1 from public.membresias actor
    where actor.usuario_id = (select auth.uid())
      and actor.organizacion_id = agenda_citas.organizacion_id
      and actor.activa = true
      and actor.rol in ('medico', 'enfermeria')
  ))
  with check (
    actualizada_por = (select auth.uid())
    and public.agenda_referencias_validas(organizacion_id, medico_id, paciente_id)
  );

notify pgrst, 'reload schema';
commit;
