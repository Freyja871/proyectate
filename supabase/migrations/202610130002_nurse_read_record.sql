-- Enfermería puede leer los paneles 1 y 2, pero no crear ni modificar
-- consultas, notas, recetas ni datos del expediente. Las tomas de signos
-- vitales se permiten únicamente mediante la política de registro independiente.

begin;

-- Lectura del expediente para personal médico y de enfermería de la misma
-- organización. Las políticas se agregan sin reemplazar las existentes.
drop policy if exists alergias_select_personal_medico_enfermeria
  on public.alergias_pacientes;
create policy alergias_select_personal_medico_enfermeria
  on public.alergias_pacientes
  for select to authenticated
  using (exists (
    select 1 from public.membresias m
    where m.usuario_id = (select auth.uid())
      and m.organizacion_id = alergias_pacientes.organizacion_id
      and m.activa = true
      and m.rol in ('medico', 'enfermeria')
  ));

drop policy if exists contactos_select_personal_medico_enfermeria
  on public.contactos_emergencia;
create policy contactos_select_personal_medico_enfermeria
  on public.contactos_emergencia
  for select to authenticated
  using (exists (
    select 1 from public.membresias m
    where m.usuario_id = (select auth.uid())
      and m.organizacion_id = contactos_emergencia.organizacion_id
      and m.activa = true
      and m.rol in ('medico', 'enfermeria')
  ));

drop policy if exists consultas_select_personal_medico_enfermeria
  on public.consultas_medicas;
create policy consultas_select_personal_medico_enfermeria
  on public.consultas_medicas
  for select to authenticated
  using (exists (
    select 1 from public.membresias m
    where m.usuario_id = (select auth.uid())
      and m.organizacion_id = consultas_medicas.organizacion_id
      and m.activa = true
      and m.rol in ('medico', 'enfermeria')
  ));

drop policy if exists notas_select_personal_medico_enfermeria
  on public.notas_consulta;
create policy notas_select_personal_medico_enfermeria
  on public.notas_consulta
  for select to authenticated
  using (exists (
    select 1 from public.membresias m
    where m.usuario_id = (select auth.uid())
      and m.organizacion_id = notas_consulta.organizacion_id
      and m.activa = true
      and m.rol in ('medico', 'enfermeria')
  ));

drop policy if exists recetas_select_personal_medico_enfermeria
  on public.recetas;
create policy recetas_select_personal_medico_enfermeria
  on public.recetas
  for select to authenticated
  using (exists (
    select 1 from public.membresias m
    where m.usuario_id = (select auth.uid())
      and m.organizacion_id = recetas.organizacion_id
      and m.activa = true
      and m.rol in ('medico', 'enfermeria')
  ));

drop policy if exists detalles_receta_select_personal_medico_enfermeria
  on public.detalles_receta;
create policy detalles_receta_select_personal_medico_enfermeria
  on public.detalles_receta
  for select to authenticated
  using (exists (
    select 1 from public.membresias m
    where m.usuario_id = (select auth.uid())
      and m.organizacion_id = detalles_receta.organizacion_id
      and m.activa = true
      and m.rol in ('medico', 'enfermeria')
  ));

-- Políticas restrictivas: aunque exista otra política permisiva amplia,
-- enfermería no puede escribir en los paneles 1 y 2 ni crear consultas.
-- Médicos y otros roles conservan sus políticas actuales.
do $$
declare
  table_name text;
  action_name text;
  policy_name text;
begin
  foreach table_name in array array[
    'pacientes',
    'alergias_pacientes',
    'contactos_emergencia',
    'consultas_medicas',
    'notas_consulta',
    'recetas',
    'detalles_receta'
  ] loop
    foreach action_name in array array['insert', 'update', 'delete'] loop
      policy_name := 'enfermeria_sin_' || action_name || '_' || table_name;
      execute format('drop policy if exists %I on public.%I', policy_name, table_name);
      if action_name = 'insert' then
        execute format(
          'create policy %I on public.%I as restrictive for insert to authenticated '
          'with check (not exists (select 1 from public.membresias m '
          'where m.usuario_id = (select auth.uid()) '
          'and m.organizacion_id = %I.organizacion_id '
          'and m.activa = true and m.rol = %L))',
          policy_name, table_name, table_name, 'enfermeria'
        );
      elsif action_name = 'update' then
        execute format(
          'create policy %I on public.%I as restrictive for update to authenticated '
          'using (not exists (select 1 from public.membresias m '
          'where m.usuario_id = (select auth.uid()) '
          'and m.organizacion_id = %I.organizacion_id '
          'and m.activa = true and m.rol = %L)) '
          'with check (not exists (select 1 from public.membresias m '
          'where m.usuario_id = (select auth.uid()) '
          'and m.organizacion_id = %I.organizacion_id '
          'and m.activa = true and m.rol = %L))',
          policy_name, table_name, table_name, 'enfermeria', table_name, 'enfermeria'
        );
      else
        execute format(
          'create policy %I on public.%I as restrictive for delete to authenticated '
          'using (not exists (select 1 from public.membresias m '
          'where m.usuario_id = (select auth.uid()) '
          'and m.organizacion_id = %I.organizacion_id '
          'and m.activa = true and m.rol = %L))',
          policy_name, table_name, table_name, 'enfermeria'
        );
      end if;
    end loop;
  end loop;
end $$;

-- Enfermería puede insertar signos, pero no corregir ni borrar una toma.
drop policy if exists enfermeria_sin_update_signos_vitales
  on public.signos_vitales;
create policy enfermeria_sin_update_signos_vitales
  on public.signos_vitales as restrictive for update to authenticated
  using (not exists (
    select 1 from public.membresias m
    where m.usuario_id = (select auth.uid())
      and m.organizacion_id = signos_vitales.organizacion_id
      and m.activa = true and m.rol = 'enfermeria'
  ));

drop policy if exists enfermeria_sin_delete_signos_vitales
  on public.signos_vitales;
create policy enfermeria_sin_delete_signos_vitales
  on public.signos_vitales as restrictive for delete to authenticated
  using (not exists (
    select 1 from public.membresias m
    where m.usuario_id = (select auth.uid())
      and m.organizacion_id = signos_vitales.organizacion_id
      and m.activa = true and m.rol = 'enfermeria'
  ));

-- Evita que otras políticas permisivas permitan ligar signos de enfermería a
-- una consulta médica; la política existente para toma independiente sigue aplicando.
drop policy if exists enfermeria_solo_insertar_signos_independientes
  on public.signos_vitales;
create policy enfermeria_solo_insertar_signos_independientes
  on public.signos_vitales as restrictive for insert to authenticated
  with check (
    not exists (
      select 1 from public.membresias m
      where m.usuario_id = (select auth.uid())
        and m.organizacion_id = signos_vitales.organizacion_id
        and m.activa = true and m.rol = 'enfermeria'
    )
    or (
      signos_vitales.consulta_id is null
      and signos_vitales.paciente_id is not null
      and signos_vitales.registrado_por = (select auth.uid())
      and signos_vitales.registro_operacion_id is not null
      and exists (
        select 1 from public.pacientes p
        where p.id = signos_vitales.paciente_id
          and p.organizacion_id = signos_vitales.organizacion_id
          and p.activo = true
      )
    )
  );

commit;
