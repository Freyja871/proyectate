-- Repara tomas de consulta que se guardaron antes de que la app incluyera
-- paciente_id en signos_vitales. Es seguro volver a ejecutarlo: solo llena
-- paciente_id cuando está vacío y consulta_id sí identifica al paciente.
update public.signos_vitales as sv
set paciente_id = cm.paciente_id
from public.consultas_medicas as cm
where sv.consulta_id = cm.id
  and sv.organizacion_id = cm.organizacion_id
  and sv.paciente_id is null;
