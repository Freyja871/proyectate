# CRIPH 1.3.0

## Crear acceso para un paciente nuevo

1. Administración registra el expediente y escribe el correo del paciente.
2. Administración abre el engrane junto al paciente. Un médico también puede abrir Acceso del paciente desde el expediente seleccionado.
3. Pulsa Crear acceso temporal. La pantalla muestra el correo y una contraseña aleatoria para entregársela al paciente. Copiar datos de acceso requiere pulsar el botón correspondiente.
4. El paciente abre CRIPH Pacientes y elige Iniciar sesión con correo y contraseña. Introduce el correo y la contraseña temporal.
5. Aparece el aviso central Bienvenido a CRIPH. Pulsa Cambiar contraseña, elige su contraseña personal y la confirma.
6. Al terminar se habilita el portal y aparece la invitación para vincular NFC en los celulares compatibles.

La contraseña temporal vence a las 24 horas para activar el expediente. El personal puede emitir otra mientras la cuenta siga pendiente, esperando un minuto entre intentos. Una cuenta que ya existía o tenía acceso utiliza la opción Administración · Vincular una cuenta existente.

## Cambiar contraseña después

En CRIPH Pacientes, abre Mi cuenta en la barra superior y selecciona Cambiar contraseña. También hay un botón en Mi perfil. El formulario pide la nueva contraseña y su confirmación. La longitud admitida es de 12 a 128 caracteres.

## Instalar

Los APK actualizan las ediciones existentes con sus mismos identificadores y firma de pruebas. Pacientes usa com.criph.portal y Profesional usa com.criph.profesional. Ambos incluyen ARM de 32 y 64 bits y x86-64 para Android 7 o posterior.

En Windows extrae todo el ZIP y abre CRIPH_Profesional.exe. Conserva la carpeta data y todos los archivos DLL junto al ejecutable.

## Servidor y organización del código

La migración 202611110001_patient_temporary_access.sql y el servicio patient-activation se desplegaron en el proyecto gktulwsunmrkonwwhgug. El servicio mantiene verify_jwt activado y comprueba la cuenta en Supabase Auth. Administración y medicina requieren membresía activa en la organización del paciente para emitir acceso temporal. El registro y la edición de datos personales siguen pasando por la función de administración existente.

Los archivos de activación y cambio de contraseña están en lib/features/patient_activation, separados en datos y presentación. El menú profesional está en patient_invitation_page.dart. El controlador de acceso móvil consulta en el servidor si queda una activación pendiente.

Las cuentas nuevas se crean mediante la API administrativa de Auth. El correo actúa como identificador y la entrega de la contraseña temporal se realiza por el personal. Se marca como confirmado administrativamente para permitir este ingreso presencial. Este proceso no comprueba la propiedad del buzón mediante un correo de confirmación.

Las contraseñas temporales son aleatorias. En la tabla de activación solo se conserva su hash para exigir un valor diferente al cambiarla. Auth conserva sus propias credenciales protegidas. La contraseña que muestra Profesional permanece en memoria mientras esa pantalla está abierta. El expediente se vincula y la membresía del paciente se habilita después del cambio de contraseña.

## Verificación

Pasaron 74 pruebas de Flutter y cinco pruebas del servicio con cuentas simuladas. Se validaron los permisos SQL en una transacción con ROLLBACK antes del despliegue. El registro completo y la entrega presencial de credenciales quedan por probar con las cuentas del equipo y un teléfono físico.
