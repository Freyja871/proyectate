-- Add appointment ownership, safe rescheduling and exact-slot conflict guard.
begin;

alter table public.agenda_citas
  add column if not exists medico_id uuid references auth.users(id);

-- Preserve old rows: prefer the creator when they are a doctor; otherwise
-- assign the appointment to an active doctor in the same organization.
update public.agenda_citas
set medico_id = coalesce(
  (
    select m.usuario_id
    from public.membresias m
    where m.organizacion_id = agenda_citas.organizacion_id
      and m.activa = true
      and m.rol = 'medico'
    order by (m.usuario_id = agenda_citas.creada_por) desc, m.usuario_id
    limit 1
  ),
  creada_por
)
where medico_id is null;

alter table public.agenda_citas
  alter column medico_id set not null;

create index if not exists agenda_citas_medico_fecha_idx
  on public.agenda_citas (organizacion_id, medico_id, programada_en);

-- A canceled appointment releases its time slot. Programmed and confirmed
-- appointments must have unique start times for the same doctor and clinic.
create unique index if not exists agenda_citas_medico_horario_uniq
  on public.agenda_citas (organizacion_id, medico_id, programada_en)
  where estado in ('programada', 'confirmada');

revoke update on public.agenda_citas from authenticated;
grant update (
  estado,
  seguimiento,
  actualizada_por,
  paciente_id,
  medico_id,
  programada_en,
  motivo
) on public.agenda_citas to authenticated;

drop policy if exists agenda_citas_insert_personal_activo
  on public.agenda_citas;
create policy agenda_citas_insert_personal_activo
  on public.agenda_citas
  for insert to authenticated
  with check (
    creada_por = (select auth.uid())
    and exists (
      select 1
      from public.membresias m
      where m.usuario_id = (select auth.uid())
        and m.organizacion_id = agenda_citas.organizacion_id
        and m.activa = true
        and m.rol in ('medico', 'enfermeria')
    )
    and exists (
      select 1
      from public.membresias medico
      where medico.usuario_id = agenda_citas.medico_id
        and medico.organizacion_id = agenda_citas.organizacion_id
        and medico.activa = true
        and medico.rol = 'medico'
    )
    and exists (
      select 1
      from public.pacientes p
      where p.id = agenda_citas.paciente_id
        and p.organizacion_id = agenda_citas.organizacion_id
        and p.activo = true
    )
  );

drop policy if exists agenda_citas_update_personal_activo
  on public.agenda_citas;
create policy agenda_citas_update_personal_activo
  on public.agenda_citas
  for update to authenticated
  using (exists (
    select 1
    from public.membresias m
    where m.usuario_id = (select auth.uid())
      and m.organizacion_id = agenda_citas.organizacion_id
      and m.activa = true
      and m.rol in ('medico', 'enfermeria')
  ))
  with check (
    actualizada_por = (select auth.uid())
    and exists (
      select 1
      from public.membresias m
      where m.usuario_id = (select auth.uid())
        and m.organizacion_id = agenda_citas.organizacion_id
        and m.activa = true
        and m.rol in ('medico', 'enfermeria')
    )
    and exists (
      select 1
      from public.membresias medico
      where medico.usuario_id = agenda_citas.medico_id
        and medico.organizacion_id = agenda_citas.organizacion_id
        and medico.activa = true
        and medico.rol = 'medico'
    )
    and exists (
      select 1
      from public.pacientes p
      where p.id = agenda_citas.paciente_id
        and p.organizacion_id = agenda_citas.organizacion_id
        and p.activo = true
    )
  );

commit;
