# CRIPH Android integrado — 1.1.0

Esta APK reúne el portal de CRIPH y el lector NFC en la misma aplicación. El proyecto fuente es `C:\TrabajosFlutter\APPCRIPH`; la aplicación lectora genérica de `SoftwareConectionNFC` se conserva como otro producto.

## Instalación y uso

1. Instala `CRIPH-Android-1.1.0-universal.apk`. La aplicación se llama **CRIPH**, con el icono del gato. Es una aplicación distinta de **Mi tarjeta NFC**.
2. Entra una vez con el correo y contraseña de tu cuenta del software. No necesitas una cuenta de administración de Supabase.
3. Si eres paciente, abre el botón **Mi tarjeta NFC** de la barra superior o de **Mi perfil**. Si no tienes tarjeta registrada, aparece **Vincular NFC**. Púlsalo y acerca la tarjeta al celular.
4. Si la tarjeta ya se registró con la app anterior, se recupera desde la misma base de datos. No necesitas registrarla de nuevo.
5. Al volver a abrir o bloquear CRIPH, el inicio muestra **Iniciar con NFC** para esa cuenta. Púlsalo: abre directamente el círculo morado en modo lectura y, si coincide la tarjeta, abre el portal en el mismo celular.
6. También puedes entrar con contraseña. Para cambiar de cuenta, usa **Usar otra cuenta**. Después de cerrar sesión por completo, caducar la sesión o instalar en otro celular, primero vuelve a identificarte con contraseña.

El botón **Vincular NFC** solo aparece tras una respuesta válida del servidor indicando que no hay tarjeta. Una desconexión muestra **Volver a consultar tarjeta**, sin convertir una cuenta ya vinculada en una nueva vinculación.

Para médicos, administración y enfermería, NFC no aparece como método de entrada. Sus sesiones restauradas también esperan un acceso explícito con correo y contraseña. Las cuentas que combinan un rol de personal con el de paciente utilizan contraseña.

## Funciones incluidas

- Portal de pacientes: inicio, perfil y expediente, consultas, medicamentos, mediciones, citas, notas y pendientes, ayuda y contacto.
- Navegación adaptada a celular y tamaños de texto del portal.
- Vinculación inicial y lectura NFC en la misma app, con estados de lectura, error, cancelación y confirmación.
- Inicio por contraseña independiente del servicio NFC.
- Guardado de notas por cuenta en el almacenamiento protegido existente del portal.
- Exportación de documentos PDF y citas ICS mediante el selector de archivos de Android; recetas mediante las opciones de impresión/compartir existentes.
- Autorización del portal de PC: mantén CRIPH abierta en el celular, inicia el acceso NFC en la PC, compara los códigos y confirma después de leer la tarjeta. Ese procedimiento es distinto de entrar en el propio celular.
- Paneles existentes de médico, administración y enfermería mediante contraseña.

La lectura necesita un celular con NFC activo e internet. La APK puede instalarse en equipos sin NFC, que conservan el acceso por contraseña. No usa puentes locales, direcciones IP, cables ni claves de API introducidas por el paciente.

## Organización del código

| Ruta dentro del proyecto | Responsabilidad |
| --- | --- |
| `lib/main.dart` | Inicializa Flutter, Supabase y almacenamiento protegido. |
| `lib/app/criph_app.dart` | Selecciona la entrada móvil en Android y conserva la de escritorio. |
| `lib/features/mobile_access/domain/` | Datos de la cuenta y rol de acceso. |
| `lib/features/mobile_access/data/` | Inicio por contraseña y consulta de membresías de la cuenta autenticada. |
| `lib/features/mobile_access/application/` | Estado de entrada, bloqueo, sesión y consulta de tarjeta. |
| `lib/features/mobile_access/presentation/` | Inicio móvil, navegación protegida y selección del portal por rol. |
| `lib/features/nfc/domain/` | Estados de tarjeta, propósito de lectura y solicitudes de PC. |
| `lib/features/nfc/data/` | RPC de Supabase y transporte del lector Android. |
| `lib/features/nfc/application/` | Lectura/vinculación/verificación y recepción de solicitudes de PC. |
| `lib/features/nfc/presentation/` | Pantallas NFC y círculo animado reutilizable. |
| `lib/features/patient_portal/` | Portal y funciones diarias de pacientes, compartidos con Windows. |
| `lib/core/files/app_file_saver.dart` | Guardado multiplataforma de archivos. |
| `android/app/src/main/kotlin/com/criph/portal/MainActivity.kt` | Registra los canales y conecta el ciclo de vida de Android. |
| `android/app/src/main/kotlin/com/criph/portal/NfcReaderChannel.kt` | Acceso al hardware NFC, sin lógica de cuentas ni base de datos. |
| `android/app/src/main/kotlin/com/criph/portal/DocumentSaveChannel.kt` | Selector de documentos de Android, sin permisos generales de almacenamiento. |
| `test/mobile_*`, `test/integrated_nfc_scan_test.dart`, `test/android_document_save_test.dart` | Pruebas del acceso, interfaz, aislamiento de rutas y guardado Android. |

Las pantallas no envían SQL ni implementan el lector. Los repositorios no navegan ni dibujan interfaces. Los controladores reciben interfaces de repositorio/lector para poder probarlos sin tarjetas ni cuentas reales. El código Kotlin no conoce usuarios, contraseñas, roles ni expedientes.

## Sesión y permisos

La sesión de Supabase se conserva con `flutter_secure_storage` también en Android. El UID leído se utiliza en memoria para la comprobación y no se guarda como contraseña. NFC desbloquea una sesión del dispositivo ya identificada: no crea acceso a cualquier cuenta a partir de un UID público.

Al dejar la app en segundo plano, se detiene el lector y se bloquea el portal. Al bloquear o cerrar sesión se eliminan también las pantallas de detalle y diálogos del portal. Las operaciones tardías de una lectura cancelada se descartan.

Permisos de Android: internet y NFC. La función NFC es opcional para instalar la APK. Las copias automáticas de los datos de la aplicación están desactivadas.

## Servidor

Se utiliza la misma configuración Supabase del proyecto CRIPH. La APK no incorpora claves administrativas. Necesita las migraciones ya preparadas:

1. `202611040001_nfc_account_link.sql`: registro y verificación de tarjeta propia.
2. `202611040002_nfc_remote_login.sql`: solicitudes temporales de acceso para PC.
3. `202611040003_nfc_patient_only.sql`: limita NFC a pacientes.

Para autorizar una PC se necesita además la Edge Function `nfc-pc-login`. Para entrar en el propio teléfono no se utiliza esa función: se verifica la tarjeta de la cuenta y se abre el portal de la sesión móvil.

No se han ejecutado cambios remotos como parte de la creación de esta APK. Si ya aplicaste estas migraciones, no necesitas volver a registrar las tarjetas. El usuario conserva acceso por contraseña aunque NFC no esté habilitado.

Comprobación del servidor durante esta entrega (4 de noviembre de 2026): el registro de tarjetas existe y el servicio de acceso de PC responde correctamente. La función de la nueva restricción a pacientes todavía no aparece publicada. Falta aplicar únicamente `202611040003_nfc_patient_only.sql`:

```powershell
cd C:\TrabajosFlutter\APPCRIPH
npx.cmd supabase@3.0.0 db query --remote=gktulwsunmrkonwwhgug --file supabase/migrations/202611040003_nfc_patient_only.sql --yes
```

Si la terminal solicita acceso, completa antes `npx.cmd supabase@3.0.0 login`. También puedes pegar el contenido de `Restringir-NFC-a-Pacientes.sql` en SQL Editor del mismo proyecto. Ese SQL conserva las tarjetas; no necesitas reinstalar el servicio remoto.

## Compilación y mantenimiento

Versión: `1.1.0+10`. Identificador Android: `com.criph.portal`. Mínimo: Android API 24 (Android 7.0). APK universal: ARM de 32 bits, ARM64 y x86_64.

El proyecto utiliza Flutter y los plugins existentes; el lector y el guardado de documentos se implementan como canales nativos pequeños, sin agregar una dependencia de NFC.

Con Flutter y JDK 21 configurados (la configuración Gradle actual no debe ejecutarse con Java 25):

```powershell
cd C:\TrabajosFlutter\APPCRIPH
flutter pub get
flutter test
flutter analyze
flutter build apk --release --no-tree-shake-icons
```

El archivo se genera en `build/app/outputs/flutter-apk/app-release.apk`. Se conserva la fuente completa de iconos para evitar los iconos ausentes observados en compilaciones anteriores.

La APK de esta entrega usa una firma de prototipo persistente. La clave local queda excluida de Git. En otro equipo, Android puede generar su clave de desarrollo habitual; para distribuir actualizaciones con la misma firma debe utilizarse la clave correspondiente. La publicación en una tienda requiere configurar una firma de distribución propia.

## Verificación

Pasaron 46 pruebas: controladores, navegación móvil, interfaz y regresiones del portal. Incluyen pacientes sin tarjeta/con tarjeta, desconexión sin falsa vinculación, personal sin NFC, rechazo de tarjeta ajena, cancelación durante verificación, confirmación de acceso de PC, eliminación de rutas clínicas al bloquear, eventos nativos de lecturas anteriores y guardado/cancelación de documentos Android. Se verificaron la firma y la integridad de la APK y la presencia del código de las tres arquitecturas.

La compilación y las comprobaciones del paquete no sustituyen la prueba física final en el celular: instalar, iniciar sesión con una cuenta de pruebas, leer la tarjeta real y abrir el expediente de esa cuenta contra el servidor habilitado.
