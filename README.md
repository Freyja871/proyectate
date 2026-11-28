# CRIPH

Sistema de gestión clínica y portal del paciente. Las tres aplicaciones comparten un proyecto Flutter y utilizan Supabase para autenticación y acceso a los datos según el rol de cada cuenta.

| Aplicación | Plataforma | Qué permite |
| --- | --- | --- |
| [CRIPH Pacientes](apps/criph/lib/main_patient.dart) | Android | Consultar citas, consultas, medicamentos y mediciones. Permite vincular una tarjeta NFC para el acceso en teléfonos compatibles. |
| [CRIPH Profesional](apps/criph/lib/main_staff.dart) | Android | Acceder a las funciones de administración, medicina y enfermería según el rol asignado. El personal entra con correo y contraseña. |
| [CRIPH Escritorio](apps/criph/lib/main.dart) | Windows | Elegir entre Paciente y Personal en una sola aplicación. El paciente puede autorizar el acceso NFC desde su teléfono. |

## Dónde está cada cosa

| Carpeta | Contenido |
| --- | --- |
| [apps/criph](apps/criph/) | Proyecto Flutter compartido, recursos, pruebas y configuración de plataformas. |
| [docs](docs/) | Guías técnicas y notas de versiones anteriores. Consulta la [guía de escritorio unificado](docs/Escritorio-unificado.md) para el flujo de Windows. |
| [supabase](supabase/) | Migraciones SQL, funciones del servidor y consultas de diagnóstico. |

## Compilar

Necesitas Flutter y el SDK de Android para los APK. Para Windows necesitas Visual Studio con la carga de trabajo **Desarrollo para el escritorio con C++**.

### Preparar el proyecto

Desde la raíz del repositorio, entra en el proyecto Flutter e instala sus dependencias.

```powershell
cd apps/criph
flutter pub get
```

Desde `apps/criph`, ejecuta el comando de la aplicación que quieras generar.

### CRIPH Pacientes · APK para Android

```powershell
flutter build apk --flavor patient --target lib/main_patient.dart --release --no-tree-shake-icons
```

**Archivo generado** `build/app/outputs/flutter-apk/app-patient-release.apk`

### CRIPH Profesional · APK para Android

```powershell
flutter build apk --flavor professional --target lib/main_staff.dart --release --no-tree-shake-icons
```

**Archivo generado** `build/app/outputs/flutter-apk/app-professional-release.apk`

### CRIPH Escritorio · Aplicación para Windows

La versión de Windows reúne el portal de pacientes y las funciones del personal en una sola aplicación. En la pantalla de inicio puedes elegir entre **Paciente** y **Personal**. En Android, esos accesos se distribuyen en dos APK independientes: **CRIPH Pacientes** para pacientes y **CRIPH Profesional** para administración, medicina y enfermería.

```powershell
flutter build windows --target lib/main.dart --release --no-tree-shake-icons
```

**Carpeta generada** `build/windows/x64/runner/Release/`. Conserva el ejecutable junto con la carpeta `data` y las DLL de la compilación.

## Conexión a Supabase

La [configuración del cliente](apps/criph/lib/core/config/supabase_config.dart) utiliza la URL del proyecto y su clave publicable. La autorización se aplica en Supabase mediante los roles y políticas de la base de datos. Para configurar otro entorno, revisa las [migraciones](supabase/migrations/) y las [funciones](supabase/functions/) desde la raíz del repositorio. Mantén las claves privadas en el servidor.
