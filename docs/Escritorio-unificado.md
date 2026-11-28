# CRIPH · Escritorio unificado 1.3.5

El código principal de Windows es `lib/main.dart`. Android conserva los puntos de entrada `main_patient.dart` y `main_staff.dart`; no se han generado nuevos APK en esta actualización.

## Abrir

Ejecutar `Abrir CRIPH.cmd` desde la raíz. Abre `dist/CRIPH-Escritorio/CRIPH.exe` junto con sus DLL y carpeta data. No mover solo el EXE.

Para ejecutar desde Visual Studio Code:

```powershell
cd C:\TrabajosFlutter\APPCRIPH
flutter run -d windows -t lib/main.dart
```

## Inicio único

- Paciente: correo y contraseña, o Iniciar con NFC. La cuenta temporal pasa primero por el aviso y cambio de contraseña.
- Personal: correo y contraseña. El servidor y las mismas políticas de los APK validan administración, medicina y enfermería. El selector no asigna roles.
- Cerrar sesión elimina las pantallas del portal y sus rutas abiertas. Una sesión restaurada no abre automáticamente los paneles de personal.

## Funciones compartidas con los APK

- Médico: menú lateral → Añadir paciente; usa el formulario existente. No se amplían los permisos de edición de pacientes ya registrados.
- Administración: ficha → Acceso del paciente para crear el acceso temporal, o Cambiar NFC para autorizar la sustitución durante 10 minutos.
- Paciente: portal con consultas, medicamentos, mediciones, citas, notas, perfil, ayuda, accesibilidad y cambio de contraseña.
- Mi tarjeta NFC muestra el estado vinculado y las instrucciones de vinculación/sustitución desde el celular. Actualizar estado vuelve a consultar el servidor.
- NFC en Windows: el usuario escribe su correo, solicita lectura, compara códigos y autoriza con la tarjeta desde CRIPH Pacientes en el celular. Windows no intenta usar el lector Android.
- La tarjeta anterior sigue activa hasta confirmar la nueva en el celular. La sustitución requiere la tarjeta anterior y la autorización administrativa.

## Organización del código

- `lib/app/desktop_app.dart`: shell único de Windows y accesibilidad.
- `lib/features/desktop_access/data`: sesión, credenciales y políticas compartidas.
- `lib/features/desktop_access/application`: estado y coordinación de acceso.
- `lib/features/desktop_access/presentation`: selector, portal por rol y configuración NFC de escritorio.
- Se reutilizan los módulos existentes de administración, expediente médico, activación, portal del paciente y NFC remoto.

Esta actualización utiliza los servicios y permisos ya implementados; no ejecuta nuevas migraciones de base de datos. Se compila la edición de escritorio; no se ejecutan pruebas funcionales por indicación del usuario.

## Corrección de Mis consultas

Los campos de las tarjetas expandidas usan texto de lectura con altura según su contenido y botones para copiar. Se conservan la nota clínica, las recetas y la descarga PDF. No se modificaron los datos ni el servidor.



## Agregar perfiles desde administración

El botón inferior «Agregar» abre el selector de perfiles. La opción Paciente está en la parte superior y conserva el formulario y la activación de pacientes. En el grupo Personal aparecen Médico y Enfermería.

Para personal, administración ingresa nombre, correo, número de empleado, contraseña inicial y, opcionalmente, cédula profesional y especialidad/área. La contraseña inicial tiene de 12 a 128 caracteres y se entrega manualmente al trabajador. No es una invitación por correo ni una contraseña temporal del portal de pacientes.

El servidor verifica la sesión, el rol de administrador y la organización antes de crear la cuenta y su membresía. Las credenciales de servicio permanecen únicamente en Supabase. Los correos existentes no cambian de contraseña ni de rol. El personal ingresa por «Personal» con correo y contraseña, sin NFC.

Código: `admin_profile_picker.dart`, `staff_registration_page.dart`, `staff_registration_repository.dart`, función `admin-staff-accounts` y migración `202611270002_admin_staff_accounts.sql`.

La migración y función están desplegadas. Se compiló Windows; no se ejecutaron pruebas ni se crearon cuentas de prueba. No se generaron nuevos APK en esta actualización.

## Directorio administrativo de usuarios · versión 1.3.5

Administración inicia con todos los perfiles de su organización: pacientes, medicina, enfermería, administración y otros roles existentes como recepción y laboratorio. El filtro Perfil muestra uno o todos los roles y el filtro Estado distingue activos/inactivos.

La búsqueda admite nombre, correo, CURP, número de empleado, cédula y especialidad. La paginación de 50 perfiles permite recorrer todos los resultados. Actualizar listado vuelve a consultar el servidor.

Las fichas de pacientes conservan las acciones de expediente y acceso. Cambiar NFC solo aparece en pacientes con expediente; nunca se dibuja en médicos, enfermería u otro personal. La sustitución requiere cuenta activa y conserva la autorización administrativa y lectura desde el celular.

El listado identifica pacientes sin cuenta, con activación pendiente, y cuentas de paciente sin expediente vinculado. No se duplican como dos fichas el expediente y su cuenta vinculada. Tras agregar un perfil se selecciona el filtro correspondiente.

Código: `admin_directory_repository.dart`, `admin_profile_directory.dart` y `admin_profile_card.dart`. La RPC de lectura `admin_listar_perfiles` verifica administración activa y organización antes de devolver datos. Migración: `202611270003_admin_profile_directory.sql`.

Se compiló Windows y se actualizó la copia anclada. No se ejecutaron pruebas funcionales ni se generaron nuevos APK.
