# Acceso de pacientes y preparación de CRIPH móvil

**Actualización:** la app completa ya está integrada en `CRIPH-Android-1.1.0-universal.apk`. Consulta `CRIPH-ANDROID-INTEGRADO.md` para instalarla, conocer la estructura del código y compilarla. La APK lectora 1.4.1 se conserva como aplicación separada.

## Regla de acceso

| Cuenta | Correo y contraseña | Vincular / usar NFC |
| --- | --- | --- |
| Paciente activo | Sí | Sí, opcional |
| Médico | Obligatorio | No |
| Administración | Obligatorio | No |
| Enfermería | Obligatorio | No |
| Cuenta con un rol de personal activo además del de paciente | Obligatorio | No |

Antes de autenticar una cuenta, el inicio permite elegir **Paciente** o **Personal**. Personal muestra solamente el formulario de correo y contraseña. Esta selección cambia la presentación, no asigna permisos: el servidor comprueba las membresías reales antes de vincular, aprobar y entregar acceso por NFC.

Los menús médico y de enfermería ya no ofrecen NFC. Las vinculaciones locales antiguas no se aceptan como permisos de acceso. La actualización SQL conserva las tarjetas registradas, pero cancela solicitudes de acceso pendientes del personal.

## Mi recomendación para la app completa del celular

Integrar el lector en el proyecto Flutter de CRIPH y reutilizar su portal de pacientes, su autenticación y su base de datos. Así el paciente usa **una sola aplicación** para su expediente, consultas, citas, seguimiento y tarjeta. La app lectora actual aporta el código de lectura, pero todavía no contiene el portal completo.

Preparar primero Android, con un mínimo inicial de API 24 (Android 7.0), y comprobar las dependencias y los dispositivos reales antes de fijar la compatibilidad de publicación. Considerar ARM64 y ARM de 32 bits al distribuir la app completa. La APK lectora que se entrega ahora es ARM64. Los equipos sin NFC mantienen acceso por contraseña; no se les presenta un lector que no pueden usar.

Referencia de plataformas de Flutter: https://docs.flutter.dev/reference/supported-platforms
Referencia de detección de NFC: https://developer.android.com/reference/android/content/pm/PackageManager#FEATURE_NFC

## Flujo propuesto para el portal dentro del celular

1. **Primera vez:** el paciente entra con su correo y contraseña. La app identifica su cuenta y consulta si tiene tarjeta registrada. No se vincula una tarjeta a una identidad desconocida.
2. **Sin tarjeta activa confirmada por el servidor:** aparece únicamente **Vincular NFC**. Al pulsarlo abre la pantalla del círculo animado azul y empieza la lectura. Al confirmar el registro se cambia el botón.
3. **Con tarjeta activa:** aparece únicamente **Iniciar con NFC**. Al pulsarlo abre el círculo en modo lectura, de otro color. Comprueba la tarjeta de esa cuenta y abre el portal de pacientes en ese mismo celular. Leer para entrar no vuelve a vincular la tarjeta.
4. **Sesión caducada, cierre de sesión o celular nuevo:** primero se identifica al paciente con correo y contraseña. Una tarjeta UID por sí sola no crea una sesión de Supabase. El acceso rápido reutiliza una sesión protegida del dispositivo o un mecanismo de autenticación aprobado por el servidor.
5. **Sin internet o error del servidor:** se muestra Reintentar. No se cambia a Vincular NFC porque una consulta haya fallado; ese botón requiere una respuesta válida de que no existe tarjeta.
6. **Personal:** solamente correo y contraseña. No aparece ninguno de los dos botones NFC, independientemente de la pantalla o dispositivo.

En un celular que ya reconoce la cuenta de paciente, la entrada queda como propones: abrir CRIPH, pulsar **Iniciar con NFC**, acercar la tarjeta y abrir el portal. Para ese acceso en el propio teléfono no hace falta una PC, cable, puente local ni comparar códigos con otro dispositivo.

La autorización de una PC desde el celular se conserva como **otra acción**, con su solicitud temporal y comparación de códigos. No debe confundirse con entrar al portal en el mismo teléfono.

## Qué ya está hecho y qué falta

**Hecho en esta actualización:** separación de entrada Paciente/Personal en Windows; eliminación de NFC del menú del personal; comprobación de roles en la app lectora; migración que limita la vinculación, verificación y autorización remota a pacientes; compilaciones Windows y Android actualizadas.

**Integrado:** el portal completo y el acceso directo con NFC ya forman parte de CRIPH Android 1.1.0. La APK 1.4.1 se conserva como app lectora separada. **Pendiente:** publicar la restricción de NFC a pacientes en el servidor y realizar la prueba física final con la cuenta de pruebas y su tarjeta.

La eliminación y sustitución de tarjetas se mantienen fuera de este cambio, como se acordó.

## Activación manual del servidor

No se han aplicado cambios remotos en esta actualización. El servidor debe tener ya la vinculación inicial de cuentas (`202611040001_nfc_account_link.sql`).

Si todavía no activaste el acceso remoto, en PowerShell:

```powershell
cd C:\TrabajosFlutter\APPCRIPH
npx.cmd supabase@3.0.0 login
```

Completa la verificación en tu navegador y terminal. Después ejecuta:

```powershell
npx.cmd supabase@3.0.0 db query --remote=gktulwsunmrkonwwhgug --file "C:\Users\sa897\Documents\Codex\2026-10-13\teno\output\Habilitar-Acceso-NFC-Remoto.sql" --yes
npx.cmd supabase@3.0.0 functions deploy nfc-pc-login --remote=gktulwsunmrkonwwhgug --use-api --no-verify-jwt --yes
```

El archivo de activación incluye el acceso remoto y la nueva restricción a pacientes; puede aplicarse de nuevo sin borrar tarjetas. Si el acceso remoto ya está desplegado, basta ejecutar la nueva restricción:

```powershell
cd C:\TrabajosFlutter\APPCRIPH
npx.cmd supabase@3.0.0 db query --remote=gktulwsunmrkonwwhgug --file supabase/migrations/202611040003_nfc_patient_only.sql --yes
```

También se entrega `Restringir-NFC-a-Pacientes.sql` para pegar únicamente esa restricción en SQL Editor cuando ya existe el servicio remoto.

## Verificación local

Se probaron la vista Personal sin botones NFC, el menú médico y de enfermería, el lector móvil sin acciones NFC para personal y las restricciones SQL de registro, verificación, aprobación y canje. Las pruebas SQL incluyen cuentas mixtas, cambio de rol tras aprobar una solicitud, cancelación de solicitudes antiguas y conservación de tarjetas.
