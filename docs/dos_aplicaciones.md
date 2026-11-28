# CRIPH 1.2.1

| Aplicación | Plataforma | Acceso |
| --- | --- | --- |
| CRIPH Pacientes | Android 7 o posterior | Cuenta de paciente. Correo y contraseña, con vinculación y acceso NFC opcionales en un teléfono compatible. |
| CRIPH Profesional | Windows 10/11 x64 y Android 7 o posterior | Cuenta activa de administración, medicina o enfermería. Inicio con correo y contraseña. |

## Instalar para pruebas

- **Android.** Abre el APK en el teléfono y autoriza al instalador si Android lo solicita. Las dos aplicaciones pueden coexistir. Pacientes conserva `com.criph.portal` y la firma de pruebas de la versión anterior. Profesional usa `com.criph.profesional`. Ambos APK incluyen ARM de 32 y 64 bits y x86-64.
- **Windows.** Extrae todo el ZIP y abre `CRIPH-Profesional/CRIPH_Profesional.exe`. Conserva `data` y los archivos DLL junto al ejecutable. Se abre con los permisos de tu cuenta de Windows y pide las credenciales habituales de CRIPH. [Distribución local de bibliotecas de Visual C++](https://learn.microsoft.com/en-au/cpp/windows/walkthrough-deploying-a-visual-cpp-application-to-an-application-local-folder?view=msvc-170)

## Accesibilidad

Abre la pestaña pequeña con flecha en el borde superior derecho y pulsa el icono de accesibilidad. Elige el tamaño del texto o activa alto contraste. Se puede usar antes de iniciar sesión y dentro de la aplicación. Los ajustes se guardan en el dispositivo. Pulsa fuera del menú o presiona Escape para cerrarlo.

## Código y compilación

Las dos aplicaciones comparten un proyecto Flutter. `lib/main_patient.dart` abre el portal de pacientes y su módulo de acceso móvil. `lib/main_staff.dart` abre el acceso de personal en `lib/features/staff_access`, con sus capas de dominio, datos, aplicación y presentación. Los módulos clínicos mantienen los permisos de cada rol. Android define las ediciones `patient` y `professional` en `android/app/build.gradle.kts`.

Ejecuta en la raíz del proyecto desde la terminal de VS Code.

```powershell
flutter pub get
flutter build apk --flavor patient --target lib/main_patient.dart --release --no-tree-shake-icons
flutter build apk --flavor professional --target lib/main_staff.dart --release --no-tree-shake-icons
flutter build windows --target lib/main_staff.dart --release --no-tree-shake-icons
```

El nivel mínimo de Android es 24, el de destino es 36 y la versión es 1.2.1 con código 12. Los APK se firmaron con la clave local de pruebas.

## Supabase

Se revisó el esquema de producción en modo de solo lectura. Las 22 tablas del esquema público tienen RLS activo y el portal filtra el expediente por usuario autenticado, organización y vínculo activo con el paciente. La restricción NFC a pacientes ya está aplicada. Estas compilaciones usan las reglas existentes y se pueden instalar sin ejecutar SQL adicional.

## Marca

Pacientes conserva el gato. Para Profesional se prepararon dos versiones del logo suministrado con ImageGen, ambas con transparencia y a 1254 × 1254 píxeles. La marca completa se usa en la pantalla de acceso. El símbolo se usa para los iconos de Android y Windows.

- `assets/branding/criph_professional_logo.png`
- `assets/branding/criph_professional_mark.png`

<details>
<summary>Instrucciones usadas para generar las imágenes</summary>

> Edit target: the attached CRIPH medical logo. Cleanly reconstruct this exact brand logo at high resolution with crisp, smooth professional vector-like edges. Preserve the medical cross fused with electronic circuit paths, green ECG pulse and blue NFC radio arcs, their geometry and green/blue palette. Preserve the centered text exactly: CRIPH and MEDICAL TECH. Remove the black background and all texture/noise; use genuine transparency. Center the complete mark and wordmark in a compact balanced square composition with modest clear padding. No new symbols or slogans, no shadows, no mockup. Asset for the Windows CRIPH Profesional login screen.

> Edit target: the attached CRIPH medical logo. Produce its matching high-resolution square application icon: ONLY the medical cross fused with green ECG pulse, blue electronic circuit paths and blue NFC radio arcs. Preserve the original mark's recognizable geometry and palette; reconstruct clean crisp vector-like edges and remove texture/noise. Remove the text CRIPH and MEDICAL TECH completely, and remove the black background. Genuine transparent background. Center the symbol with about 12 percent safe padding so it remains legible as a small desktop icon. No new elements, no shadows, no mockup.

</details>
