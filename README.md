# CRIPH

Aplicación de escritorio y móvil para la gestión clínica de CRIPH, desarrollada con Flutter y Supabase.

## Requisitos

- Flutter SDK estable
- Git
- Proyecto Supabase configurado para la aplicación
- Para compilar en Windows: Visual Studio con la carga de trabajo **Desarrollo para el escritorio con C++**

## Ejecutar en desarrollo

```powershell
flutter pub get
flutter run -d windows
```

Para otros destinos, consulta los dispositivos disponibles con `flutter devices` y pasa el identificador correspondiente a `flutter run -d`.

## Base de datos

Las migraciones SQL están en `supabase/migrations/`. Aplícalas en orden cronológico al proyecto Supabase antes de probar funciones que dependan de ellas. La aplicación requiere configuración de Supabase para conectarse.

Usa únicamente la clave publicable en la aplicación cliente. Nunca guardes contraseñas, claves `service_role`, tokens privados ni archivos `.env` en Git. Los archivos locales de credenciales y de firma están excluidos mediante `.gitignore`.

## Estructura

- `lib/`: aplicación Flutter, organizada por funcionalidades
- `supabase/migrations/`: esquema, políticas y funciones de base de datos
- `test/`: pruebas del proyecto
- `android/`, `ios/`, `linux/`, `macos/`, `web/`, `windows/`: destinos Flutter
