-- Toma de signos vitales independiente de una consulta médica.
-- Aplicar primero en un proyecto Supabase de desarrollo y revisar los resultados.

begin;

alter table public.signos_vitales
  add column if not exists paciente_id uuid references public.pacientes(id),
  add column if not exists registro_operacion_id uuid;

alter table public.signos_vitales
  alter column consulta_id drop not null;

-- Completa paciente_id en las tomas históricas enlazadas a una consulta.
update public.signos_vitales as sv
set paciente_id = cm.paciente_id
from public.consultas_medicas as cm
where sv.consulta_id = cm.id
  and sv.paciente_id is null;

create unique index if not exists signos_vitales_operacion_uidx
  on public.signos_vitales (registro_operacion_id)
  where registro_operacion_id is not null;

alter table public.signos_vitales enable row level security;

-- Enfermería puede localizar pacientes activos de su propia organización.
drop policy if exists pacientes_select_personal_medico_enfermeria
  on public.pacientes;
create policy pacientes_select_personal_medico_enfermeria
  on public.pacientes
  for select
  to authenticated
  using (
    activo = true
    and exists (
      select 1
      from public.membresias as m
      where m.usuario_id = (select auth.uid())
        and m.organizacion_id = pacientes.organizacion_id
        and m.activa = true
        and m.rol in ('medico', 'enfermeria')
    )
  );

-- El personal médico y de enfermería puede consultar los signos de su organización.
drop policy if exists signos_select_personal_medico_enfermeria
  on public.signos_vitales;
create policy signos_select_personal_medico_enfermeria
  on public.signos_vitales
  for select
  to authenticated
  using (
    exists (
      select 1
      from public.membresias as m
      where m.usuario_id = (select auth.uid())
        and m.organizacion_id = signos_vitales.organizacion_id
        and m.activa = true
        and m.rol in ('medico', 'enfermeria')
    )
  );

-- Enfermería puede agregar una toma independiente únicamente a un paciente
-- activo de su organización y queda registrada con su propio usuario.
drop policy if exists signos_insert_enfermeria_paciente
  on public.signos_vitales;
create policy signos_insert_enfermeria_paciente
  on public.signos_vitales
  for insert
  to authenticated
  with check (
    consulta_id is null
    and paciente_id is not null
    and registrado_por = (select auth.uid())
    and registro_operacion_id is not null
    and exists (
      select 1
      from public.membresias as m
      where m.usuario_id = (select auth.uid())
        and m.organizacion_id = signos_vitales.organizacion_id
        and m.activa = true
        and m.rol = 'enfermeria'
    )
    and exists (
      select 1
      from public.pacientes as p
      where p.id = signos_vitales.paciente_id
        and p.organizacion_id = signos_vitales.organizacion_id
        and p.activo = true
    )
  );

commit;
