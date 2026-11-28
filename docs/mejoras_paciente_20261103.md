# Cambios del portal del paciente

## Incluidos en la aplicación

| Recomendación aprobada | Implementación |
|---|---|
| Inicio separado del perfil | Inicio con próxima cita, últimas fechas y acceso a notas; perfil independiente. |
| Cabecera compacta | Nombre como acceso al perfil; correo dentro del perfil. |
| Medicamentos estructurados | Nombre, concentración, cantidad, vía, frecuencia, duración y notas originales; información ausente explícita. |
| Consulta comprensible | Motivo, diagnóstico, indicaciones, medicamentos y receta primero. Nota original y números de documento al final. |
| Fechas de medición y consulta del portal | Ambas fechas separadas. Una medición de otro día lleva Medición anterior. |
| Unidades | Presión arterial en mmHg, peso kg, estatura cm, temperatura °C y saturación %. |
| Preparación de citas | Modalidad, lugar, enlace HTTPS y preparación publicados por administración. |
| Calendario | Archivo ICS para próximas citas vigentes, hora UTC y aviso de que no sincroniza los cambios futuros. |
| Notas personales | Edición, filtros, fecha opcional, relación con cita y eliminación con Deshacer. |
| Preparar próxima consulta | Selección de notas y preguntas para exportar a PDF, con fuente Roboto incluida. |
| Alergias | Información desconocida, declaración del paciente y alergias registradas distinguibles; un registro activo no queda oculto por una declaración. |
| Ayuda y contactos | Contactos para citas, indicaciones y acceso, con teléfono, correo, horarios e instrucciones publicadas. |
| Accesibilidad | Texto 100/125/150/200 % persistente, menú móvil Más, desplazamiento y controles con nombres. |

Las notas siguen siendo locales, protegidas y separadas por cuenta y organización. No son mensajes al equipo médico. Sus fechas no programan notificaciones.

## Activación del contenido publicado por administración

1. En el mismo proyecto Supabase de la aplicación, ejecutar completo `supabase/migrations/202611030001_patient_experience.sql`. Requiere el portal anterior instalado.
2. Entrar como administrador en Administración de pacientes y usar el botón Información para pacientes (icono de atención).
3. Seleccionar Contactos y cómo agendar para publicar contactos y horarios reales; Preparación de una cita para seleccionar una cita y completar sus datos; Declaración de alergias para registrar la información comunicada por un paciente.
4. En la cuenta del paciente, actualizar la información.

Hasta activar y completar esos datos, la app muestra que están pendientes de publicar; no inventa contactos ni preparación. El historial anterior puede seguir leyéndose sin la nueva migración. No se han ejecutado cambios en el servidor desde este chat.

## Pendientes

| Estado | Función no incluida | Condición |
|---|---|---|
| ⚠️ | Tratamiento marcado como vigente o suspendido | Necesita un estado y fechas confirmados por el profesional. |
| ⚠️ | Gráficas de mediciones | Revisar calidad de registros y diseño de huecos/unidades. |
| ⚠️ | Explicaciones médicas educativas | Contenido revisado por el equipo clínico. |
| ❌ | Semáforo universal, diagnóstico o alarmas sobre mediciones históricas | No se debe interpretar automáticamente el estado de salud sin contexto. |
| ⚠️ | Confirmar, cancelar o reprogramar citas por el paciente | Reglas de servicio y flujo administrativo con confirmación. |
| ⚠️ | Solicitudes de corrección y edición de contacto por el paciente | Bandeja de atención y autorización de cambios. |
| ⚠️ | Documentos agrupados y resultados de laboratorio | Integración de archivos, permisos y estado de revisión. |
| ⚠️ | Mensajería y acceso de cuidadores | Personal que responda y permisos autorizados/revocables. |
| ⚠️ | Expedientes clínicos sin conexión | Cifrado, vigencia y permisos de datos guardados. |
| ⚠️ | Recordatorios y notificaciones automáticas | Preferencias, permisos de cada dispositivo y reglas explícitas. |

## Verificación

21 pruebas Flutter pasaron. La migración se aplicó dos veces en un PostgreSQL temporal y se comprobaron lectura propia, bloqueo de acceso anónimo, bloqueo de escritura por paciente, pertenencia a organización y prioridad de alergias clínicas registradas. Esto no sustituye la activación y prueba de integración en Supabase real.
