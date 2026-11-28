# Integración del portal del paciente

Se integró la base de `C:\copiar_equipo_criph\proyectate` en APPCRIPH conservando el acceso actual con contraseña y NFC opcional. La configuración pública de Supabase de ambos proyectos coincide. Los cambios de fin de línea no se trataron como cambios funcionales.

## Funciones

- **Mis datos:** identificación, alergias y contactos de emergencia.
- **Consultas:** historial, notas para el paciente, tratamiento y recetas; reutiliza la impresión y descarga PDF existentes.
- **Signos vitales:** última toma e historial, incluidas las tomas independientes de enfermería.
- **Mis citas:** agenda real, próximas citas y citas anteriores/canceladas, con médico, horario y estado. Las consultas anteriores no se usan como citas.
- Interfaz con navegación lateral en escritorio y navegación inferior en pantallas pequeñas.
- Actualizar, reintentar y cerrar la sesión local disponibles incluso si falla la carga del expediente.

El paciente no puede editar los datos clínicos, registrar consultas ni cambiar citas desde este portal.

## Activar Supabase

Ejecutar en el SQL Editor del mismo proyecto el archivo completo:

`supabase/migrations/202610210001_patient_portal.sql`

Requiere que las migraciones anteriores de APPCRIPH estén aplicadas, incluida `202610140005_appointment_management.sql`. La migración se ejecuta dentro de una transacción y puede volver a ejecutarse. Conserva los roles previamente permitidos y agrega `paciente` al check conocido si falta; no convierte cuentas del personal en pacientes.

La migración crea:

- `portal_paciente_accesos`: relación explícita entre cuenta, expediente y organización; un expediente por cuenta en cada organización.
- `paciente_leer_portal`: lectura del expediente que corresponde a `auth.uid()` con membresía activa de paciente. No acepta un UUID de paciente del cliente.
- RPC administrativas para consultar, vincular, reactivar y quitar el vínculo.
- Lectura de la membresía propia y restricciones a las tablas clínicas para el rol paciente. La tabla de vínculos no admite escritura directa desde el cliente.

Las funciones fijan `search_path` y validan sesión, organización y rol. `anon` no puede ejecutarlas. Se mantiene RLS en las tablas clínicas; el portal obtiene únicamente los campos de su propio expediente mediante la RPC. Las restricciones de tablas también se aplican a membresías de paciente inactivas.

No se modifica la contraseña ni se necesitan claves administrativas dentro de Flutter. La migración no crea usuarios en Authentication ni vincula automáticamente cuentas por correo, CURP o nombre.

## Vincular una cuenta

1. Crear o usar una cuenta existente en Supabase Authentication. Por ejemplo, la cuenta de pruebas `jesusdelahuerta@gmail.com` que ya se creó en el proyecto.
2. Entrar a CRIPH como administrador de la organización.
3. En **Administración de pacientes**, buscar el expediente correcto. Si aún no existe, registrarlo primero.
4. Pulsar **Acceso del paciente** (icono de cuenta junto a Editar).
5. Escribir el correo de la cuenta. Si todavía no tiene membresía de paciente, introducir un número de acceso único compatible con el tipo de `numero_empleado` del despliegue. Para la cuenta de prueba se propuso `990003`; comprobar que no esté ocupado por otra cuenta.
6. Pulsar **Vincular cuenta**. La RPC crea el perfil público y la membresía si faltan, o reactiva una membresía existente de paciente. Una cuenta con otro rol se rechaza sin cambiarlo.
7. Cerrar la sesión del administrador y entrar con la cuenta del paciente mediante el botón normal de correo y contraseña.

Para cambiar el titular de un expediente, quitar primero el vínculo anterior y crear el nuevo. Quitar el vínculo conserva los datos clínicos y la cuenta, pero las lecturas posteriores del portal ya no pueden obtener el expediente. Los datos que una persona ya hubiera visto en pantalla no pueden retirarse retroactivamente.

## Comprobación del servidor

`supabase/diagnostics/portal_paciente_estado.sql` permite revisar la instalación y las cuentas vinculadas desde el SQL Editor, sin mostrar contraseñas o tokens. No cambia datos.

Una respuesta de red correcta a Supabase no confirma que la migración esté aplicada o que una cuenta esté vinculada. Esas comprobaciones se informan por separado.

## Revisión y compilación

- El repositorio recibido buscaba el expediente probando nombres de columnas de correo y no incluía la migración de acceso del paciente. Se completó una relación explícita de cuenta, expediente y organización.
- El modelo recibido agrupaba consultas como citas. Ahora las citas proceden de `agenda_citas` y las consultas de `consultas_medicas`.
- Se conectaron los componentes del portal y se añadieron actualización, cierre de sesión, estados vacíos y recuperación de errores.
- Se incorporó la corrección del compañero que comprueba `mounted` después de guardar una consulta antes de volver a la pantalla anterior.
- El acceso actual conserva contraseña, almacenamiento seguro y NFC opcional.
- Windows Debug compiló correctamente. La copia completa está en `build/windows/portal-paciente-integrado` y **Abrir CRIPH.cmd** apunta a esa carpeta.
- `dart analyze lib` terminó sin errores ni advertencias. Permanecen cinco observaciones de estilo previas en archivos NFC.
- La migración compiló y admitió una segunda aplicación en un PostgreSQL temporal con un esquema de apoyo basado en el código del proyecto. La estructura y los privilegios del servidor real se verifican al aplicarla allí.

La activación remota de la migración y el acceso con una cuenta real de paciente quedan pendientes. El chat no dispone de una conexión administrativa a la base de Supabase.

## Mejoras para consultar desde casa

- Resumen con la próxima cita vigente, última consulta y última medición, con accesos directos a los paneles.
- Búsqueda local de consultas por médico, medicamento, motivo, diagnóstico y fecha (dd/mm/aaaa); filtro de consultas con medicamentos y botón para limpiar. Se mantienen imprimir y descargar las recetas.
- Citas con fecha y hora local, etiquetas Hoy/Mañana y estado visible; copiar datos de una cita mediante una acción explícita.
- Botón de letra grande para la lectura en la sesión actual. Los datos de contacto se acomodan en columna en teléfonos.
- Fecha de actualización de la información y fecha de la medición visibles; copiar el teléfono de un contacto de emergencia, incluso si solo hay uno.

Se usa el expediente autorizado por la RPC actual. Estas mejoras no añaden recordatorios en segundo plano, no interpretan mediciones ni cambian tratamientos. La activación del portal y la vinculación de la cuenta en el servidor siguen siendo requisitos para usarlo con un paciente real.

Verificación: 12 pruebas Flutter correctas, incluidas cuatro pruebas nuevas de resumen, búsqueda, accesibilidad móvil y copia de citas.

## Seguimiento personal
La quinta pestaña permite guardar pendientes y preguntas para la consulta, marcarlos como terminados y eliminarlos con confirmación. Usa almacenamiento protegido, separado por proyecto, organización y cuenta; no se sincroniza con Supabase ni envía mensajes al personal. Permanece disponible aunque falle la lectura del expediente. Guardar una pregunta no crea una consulta ni un recordatorio automático.
