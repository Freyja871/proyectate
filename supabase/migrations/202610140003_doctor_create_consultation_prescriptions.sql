-- Permite que cada médico guarde recetas estructuradas en sus propias
-- consultas. Enfermería mantiene acceso de lectura, sin permisos de escritura.

begin;

drop policy if exists medico_insertar_recetas_en_consulta_propia
  on public.recetas;
create policy medico_insertar_recetas_en_consulta_propia
  on public.recetas
  for insert
  to authenticated
  with check (
    exists (
      select 1
      from public.membresias as m
      join public.consultas_medicas as cm
        on cm.organizacion_id = m.organizacion_id
      where m.usuario_id = (select auth.uid())
        and m.organizacion_id = recetas.organizacion_id
        and m.activa = true
        and m.rol = 'medico'
        and cm.id = recetas.consulta_id
        and cm.medico_id = (select auth.uid())
        and cm.creada_por = (select auth.uid())
    )
  );

drop policy if exists medico_insertar_detalles_receta_propia
  on public.detalles_receta;
create policy medico_insertar_detalles_receta_propia
  on public.detalles_receta
  for insert
  to authenticated
  with check (
    exists (
      select 1
      from public.recetas as r
      join public.consultas_medicas as cm
        on cm.id = r.consulta_id
        and cm.organizacion_id = r.organizacion_id
      join public.membresias as m
        on m.organizacion_id = cm.organizacion_id
      where r.id = detalles_receta.receta_id
        and r.organizacion_id = detalles_receta.organizacion_id
        and m.usuario_id = (select auth.uid())
        and m.activa = true
        and m.rol = 'medico'
        and cm.medico_id = (select auth.uid())
        and cm.creada_por = (select auth.uid())
    )
  );

commit;
