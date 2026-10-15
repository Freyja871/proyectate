-- Agenda compartida de citas y notas de seguimiento por organización.
begin;

create table if not exists public.agenda_citas (
  id uuid primary key default gen_random_uuid(),
  organizacion_id uuid not null,
  paciente_id uuid not null references public.pacientes(id),
  programada_en timestamptz not null,
  motivo text not null check (char_length(trim(motivo)) between 1 and 500),
  estado text not null default 'programada'
    check (estado in ('programada', 'confirmada', 'atendida', 'cancelada', 'no_asistio')),
  seguimiento text not null default '' check (char_length(seguimiento) <= 3000),
  creada_por uuid not null references auth.users(id),
  actualizada_por uuid references auth.users(id),
  creada_en timestamptz not null default now(),
  actualizada_en timestamptz not null default now()
);

create index if not exists agenda_citas_organizacion_fecha_idx
  on public.agenda_citas (organizacion_id, programada_en);
create index if not exists agenda_citas_paciente_fecha_idx
  on public.agenda_citas (paciente_id, programada_en desc);

alter table public.agenda_citas enable row level security;
grant select, insert, update on public.agenda_citas to authenticated;
revoke update on public.agenda_citas from authenticated;
grant update (estado, seguimiento, actualizada_por)
  on public.agenda_citas to authenticated;

drop policy if exists agenda_citas_select_personal_activo
  on public.agenda_citas;
create policy agenda_citas_select_personal_activo
  on public.agenda_citas
  for select to authenticated
  using (exists (
    select 1
    from public.membresias m
    where m.usuario_id = (select auth.uid())
      and m.organizacion_id = agenda_citas.organizacion_id
      and m.activa = true
      and m.rol in ('medico', 'enfermeria')
  ));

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
      from public.pacientes p
      where p.id = agenda_citas.paciente_id
        and p.organizacion_id = agenda_citas.organizacion_id
        and p.activo = true
    )
  );

create or replace function public.actualizar_agenda_cita_timestamp()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.actualizada_en := now();
  return new;
end;
$$;

drop trigger if exists agenda_citas_actualizada_en
  on public.agenda_citas;
create trigger agenda_citas_actualizada_en
  before update on public.agenda_citas
  for each row execute function public.actualizar_agenda_cita_timestamp();

commit;
