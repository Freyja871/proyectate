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

Desde la raíz del repositorio, ejecuta:

```powershell
cd apps/criph
flutter pub get
```

Ejecuta el comando de la aplicación que quieras generar:

```powershell
# CRIPH Pacientes
flutter build apk --flavor patient --target lib/main_patient.dart --release --no-tree-shake-icons

# CRIPH Profesional
flutter build apk --flavor professional --target lib/main_staff.dart --release --no-tree-shake-icons

# CRIPH Escritorio
flutter build windows --target lib/main.dart --release --no-tree-shake-icons
```

Los APK quedan en `apps/criph/build/app/outputs/flutter-apk/` y la compilación de Windows x64 en `apps/criph/build/windows/x64/runner/Release/`. Conserva el ejecutable de Windows junto con la carpeta `data` y las DLL de la compilación.

## Conexión a Supabase

La [configuración del cliente](apps/criph/lib/core/config/supabase_config.dart) utiliza la URL del proyecto y su clave publicable. La autorización se aplica en Supabase mediante los roles y políticas de la base de datos. Para configurar otro entorno, revisa las [migraciones](supabase/migrations/) y las [funciones](supabase/functions/) desde la raíz del repositorio. Mantén las claves privadas en el servidor.
