> Actualización: NFC es exclusivo para pacientes. El personal utiliza correo y contraseña. Lee CRIPH-MOVIL-Y-ROLES.md y aplica también la migración 202611040003_nfc_patient_only.sql. La app lectora actual es 1.4.1.

# Acceso a CRIPH desde el celular con NFC

## Flujo del usuario

1. Actualizar el celular con **Mi-Tarjeta-NFC-1.4.1-Android-arm64.apk**. La tarjeta previamente vinculada sigue registrada.
2. En CRIPH de la PC, pulsar **Iniciar con NFC** y escribir el correo de la cuenta.
3. Abrir **Mi tarjeta NFC** en el celular con la misma cuenta iniciada. Si ya está abierta, recibe la solicitud automáticamente.
4. El círculo cambia a morado y activa la lectura. Acercar la tarjeta vinculada.
5. Comparar el código de ocho caracteres de ambas pantallas y pulsar **Los códigos coinciden: autorizar acceso** en el celular.
6. La PC abre una sesión propia de esa cuenta y carga su portal según el rol activo.

Funciona por internet con Wi-Fi o datos móviles. Este modo no necesita NFC Bridge ni estar en la misma red local que la PC. El puente y lector USB anteriores siguen en opciones avanzadas.

La PC permite **Cancelar proceso** y **Volver a intentar**. Reintentar cancela la solicitud anterior y crea otra con un código diferente. Si el celular está cerrado, hay que abrirlo; la PC no puede abrirlo a la fuerza. Las solicitudes vencen a los dos minutos.

## Activación del servidor: una vez por administración

Esta versión necesita **dos componentes nuevos**. El SQL de vinculación inicial de tarjetas de la versión 1.3 no incluye el acceso remoto.

1. Ejecutar completo **Habilitar-Acceso-NFC-Remoto.sql** en el mismo proyecto de Supabase que usan las aplicaciones.
2. Publicar la Edge Function **nfc-pc-login**, incluyendo **index.ts** y **handler.ts**, con los archivos del paquete **Activar-NFC-Remoto.zip**. Utiliza las variables internas `SUPABASE_URL` y `SUPABASE_SERVICE_ROLE_KEY` del servidor; no copiar la clave administrativa en las aplicaciones.
3. La función tiene desactivada la comprobación JWT de la pasarela solamente en este endpoint: la creación de solicitud precede al inicio de sesión. Las operaciones de la PC se protegen con un secreto aleatorio de 256 bits; la aprobación del celular exige su sesión válida y la tarjeta correspondiente. No desactivar la seguridad global del proyecto.

Con Supabase CLI 3, después de `npx supabase login`, los comandos son:

```powershell
cd C:\TrabajosFlutter\APPCRIPH
npx supabase db query --remote=gktulwsunmrkonwwhgug --file supabase/migrations/202611040002_nfc_remote_login.sql --yes
npx supabase functions deploy nfc-pc-login --remote=gktulwsunmrkonwwhgug --use-api --no-verify-jwt --yes
```

Estos comandos apuntan solamente a la migración nueva y a esa función. No ejecutar `db reset`, `db push` de todo el historial ni `functions deploy --prune` para esta activación.

## Qué protege el flujo

- El celular verifica y autoriza la tarjeta de su propia cuenta; no asigna roles.
- La PC solo puede consultar o canjear su solicitud con el secreto que generó.
- Cada autorización se consume una sola vez, de forma atómica. Rechazar, cancelar o dejar vencer impide el canje.
- El servidor emite un canje de Auth para una sesión independiente de la PC. No comparte la contraseña ni el refresh token del celular y no guarda tokens de sesión en la tabla de solicitudes.
- Los permisos del portal y del expediente siguen verificándose con Supabase Auth y las membresías existentes.
- El UID sigue siendo un identificador copiable de prototipo; la confirmación de código y la sesión del celular forman parte de la autorización.

## Verificación

Se probaron las interfaces, el cambio automático a lectura, el bloqueo de tarjetas ajenas, la confirmación explícita, la cancelación y el reintento. La migración se aplicó dos veces en una base temporal y se comprobó consumo único concurrente, caducidad y aislamiento de cuentas. La función de servidor pasó validación de tipos y tres pruebas de emisión de credenciales.

El despliegue en Supabase y la prueba completa con el celular y la PC físicos deben completarse antes de dar este acceso por operativo.
