# Acceso del médico con NFC (prototipo Windows)

La integración consume NFC Bridge por HTTP en `127.0.0.1`. El puente sigue siendo genérico: no contiene correos, contraseñas, roles ni datos de CRIPH.

El botón **Iniciar sesión** autentica el correo y la contraseña directamente con Supabase. Funciona sin tarjeta y sin NFC Bridge. **Iniciar con NFC** es un método opcional y permanece deshabilitado cuando no hay una tarjeta vinculada a una sesión válida. La pantalla de entrada de una sesión restaurada se controla independientemente de la vinculación NFC.

## Primera vinculación

1. Cierra el puente anterior y abre la versión actualizada de NFC Bridge.
2. En **Teléfono NFC**, elige la IP de la PC e inicia la recepción. Se inicia también la API local (por defecto puerto 8765).
3. Configura el móvil con la IP, puerto 8766 y **clave del teléfono**. Lee la tarjeta y revisa el UID en **Lecturas recientes** de la PC.
4. En CRIPH abre **Configurar acceso con tarjeta** desde el inicio de sesión, o **Acceso con tarjeta NFC** en el menú del médico.
5. Los campos iniciales son `aswattsonp@gmail.com` y `7083658E3F2004`. Escribe la contraseña únicamente en CRIPH. Se valida con Supabase y se comprueba una membresía activa con rol `medico`.
6. Pulsa **Cargar datos del puente** para completar el puerto y la API key automáticamente, comprueba la conexión y pulsa **Guardar vinculación**.
7. Volverás al inicio. Puedes usar **Iniciar sesión** con contraseña o **Iniciar con NFC**. Esta segunda opción abre el lector; espera **Puente conectado. Acerca la tarjeta ahora** y vuelve a acercar la tarjeta. Se abre el panel médico tras verificar la cuenta y su membresía en Supabase.

No hace falta ejecutar SQL para esta integración. La cuenta debe existir previamente y tener una membresía médica activa. La app no crea usuarios ni cambia roles.

## Bloqueo y cierre de sesión

- **Bloquear acceso** cierra las pantallas clínicas y conserva la sesión protegida para reabrirla con la tarjeta.
- Al volver a abrir CRIPH se muestra la pantalla de entrada con ambos métodos; NFC es opcional.
- **Entrar con correo y contraseña** desde la pantalla NFC vuelve al formulario normal y conserva la vinculación. **Cerrar sesión** invalida la sesión correspondiente; hay que autenticarse con contraseña para reactivar el acceso por tarjeta.
- Una sesión vencida o revocada, o una membresía desactivada, no obtiene acceso por presentar el UID.
- Para reemplazar tarjeta o conexión se vuelve a solicitar la contraseña. La vinculación solo se puede quitar desde una sesión desbloqueada.

## Datos guardados

La sesión Supabase y la configuración NFC se guardan con `flutter_secure_storage` en Windows. Una sesión anterior almacenada en preferencias se migra y se elimina de esas preferencias. No se guarda la contraseña. El UID tampoco contiene el identificador de Supabase.

La lectura se consulta cada 800 ms con `X-API-Key`. Se usa `sessionId` y `latestSequence` del puente; se descarta el historial al conectar, reconectar o reiniciar. Solo se aceptan eventos nuevos, con una antigüedad máxima de 10 segundos y UID coincidente. Nunca se abre el panel por consultar una lectura vieja de `/scans/latest`.

## Alcance

Este acceso por UID es para un prototipo en una computadora y red de confianza. Un UID puede copiarse; no sustituye un segundo factor para un despliegue real. La recepción móvil sigue usando HTTP local. Supabase continúa validando identidad, rol y permisos; las políticas de datos permanecen vigentes.

La lectura física desde el teléfono y la vinculación con la cuenta deben completarse en el equipo del usuario. No se debe compartir su contraseña ni publicar las claves del puente.

## Archivos actualizados

Abre **Abrir CRIPH.cmd** desde la raíz de este proyecto y **Abrir NFC Bridge.cmd** desde la raíz del puente. El acceso directo de CRIPH abre la copia completa en `build/windows/portal-paciente-integrado`, empaquetada por separado para evitar el bloqueo de DLL de una app anterior abierta. Cierra las ventanas anteriores antes de abrirla. La versión de Windows del puente debe indicar **1.2.0**. El APK para Xiaomi está en `mobile/build/app/outputs/flutter-apk/app-arm64-v8a-debug.apk` dentro del proyecto del puente.

Si la lectura no se entrega, en el puente abre **Teléfono NFC → Permitir celular en red privada**. Windows pide autorización de administrador para una regla limitada a ese programa, el puerto del teléfono y la subred privada. La app móvil informa cuál UID está pendiente y cuál fue confirmado por la PC.

Si Supabase rechaza el acceso, `supabase/diagnostics/credenciales_prueba.sql` permite comprobar la cuenta y su estado; `auth_login_lookup.sql` comprueba los filtros internos de búsqueda. Estas consultas no validan la contraseña.

El acceso normal y la vinculación NFC usan `signInCriphWithPassword`: envían el correo y la contraseña actual por HTTPS como JSON UTF-8 a Auth. Después, `setSession` verifica el token con Supabase y activa la sesión del SDK. Se mantienen el almacenamiento seguro, la renovación y las políticas de acceso.

En una compilación Debug, la consola muestra `CRIPH Auth` con el proyecto, estado HTTP, código de error e identificador de la solicitud. No muestra contraseñas ni tokens. Un error al abrir la sesión después de validar la cuenta se informa por separado.

Si falla el acceso con correo, el aviso incluye **Ver detalle → Copiar diagnóstico**. Ese informe contiene la versión, cuenta enviada, método, proyecto, estado HTTP, código e identificador de solicitud; no incluye contraseñas ni tokens. Al empezar un acceso con correo se limpian los avisos de NFC anteriores.

En Windows, un rechazo `400 invalid_credentials` de Dart se compara una sola vez con el cliente HTTP de .NET usando los mismos bytes de JSON. No se reintentan errores de límite de intentos, disponibilidad o configuración. El informe muestra el resultado de ambos clientes. Si .NET valida la cuenta, su sesión se entrega al SDK de Supabase para verificarla y abrirla normalmente. La contraseña no se modifica ni se guarda.

**Ver detalle → Ingresar desde Windows** permite introducir la contraseña con el diálogo nativo de Windows y autenticarla desde .NET, para aislar la captura de texto de Flutter. Se solicita la contraseña de CRIPH, no el PIN del equipo. Cancelar esa ventana no provoca un nuevo intento. La comunicación entre CRIPH y el proceso local usa conductos anónimos; los argumentos solo contienen código constante. No se escriben contraseñas o tokens en archivos ni en la consola.

Si VS Code marca `awaitingEntry` como inexistente, revisa si hay una pestaña del controlador con cambios sin guardar. La versión guardada del controlador declara ese campo. Compara los cambios antes de guardar una pestaña antigua sobre los archivos actualizados; vuelve a abrir desde disco y reinicia el servidor de análisis Dart si es necesario. Para aplicar cambios de inicio de sesión, cierra CRIPH y vuelve a ejecutarlo; una recarga en caliente puede conservar el cliente anterior.
