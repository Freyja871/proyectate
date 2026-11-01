import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/nfc_access_controller.dart';
import '../data/nfc_bridge_client.dart';
import '../data/nfc_connection_input.dart';
import '../data/password_sign_in.dart';
import '../data/nfc_local_settings_stub.dart'
    if (dart.library.io) '../data/nfc_local_settings_io.dart';

class NfcAccessPage extends StatefulWidget {
  const NfcAccessPage({super.key});
  @override
  State<NfcAccessPage> createState() => _NfcAccessPageState();
}

class _NfcAccessPageState extends State<NfcAccessPage> {
  final _access = NfcAccessController.instance;
  final _form = GlobalKey<FormState>();
  late final _port = TextEditingController(text: _access.port.toString());
  late final _key = TextEditingController(text: _access.apiKey);
  late final _email = TextEditingController(text: _access.email);
  late final _uid = TextEditingController(text: _access.uid);
  final _password = TextEditingController();
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    if (_key.text.isEmpty) _fillFromBridge(silent: true);
  }

  Future<void> _fillFromBridge({bool silent = false}) async {
    try {
      final settings = await readNfcBridgeSettings();
      if (!mounted) return;
      if (settings == null) {
        if (!silent) {
          setState(
            () => _message =
                'Abre primero NFC Bridge en esta computadora o copia manualmente el puerto y la API key.',
          );
        }
        return;
      }
      if (silent && _key.text.isNotEmpty) return;
      setState(() {
        _port.text = settings['port'].toString();
        _key.text = settings['apiKey'] as String;
        if (!silent) {
          _message = 'Datos del puente cargados. Pulsa Comprobar conexión.';
        }
      });
    } catch (_) {
      if (mounted && !silent) {
        setState(
          () => _message =
              'No se pudo leer la configuración del puente. Puedes copiarla manualmente.',
        );
      }
    }
  }

  @override
  void dispose() {
    for (final controller in [_port, _key, _email, _uid, _password]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _connect({bool pair = false}) async {
    if (!_form.currentState!.validate()) return;
    if (pair && _password.text.isEmpty) {
      setState(() => _message = 'Escribe la contraseña de la cuenta médica.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (pair) {
        await _access.pair(
          email: _email.text,
          password: _password.text,
          uid: _uid.text,
          port: parseNfcBridgePort(_port.text)!,
          apiKey: _key.text.trim(),
        );
        if (!mounted) return;
        _password.clear();
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else {
        final message = await _access.checkBridge(
          parseNfcBridgePort(_port.text)!,
          _key.text.trim(),
        );
        if (mounted) setState(() => _message = message);
      }
    } on NfcBridgeException catch (error) {
      if (mounted) setState(() => _message = error.message);
    } on PasswordSignInException catch (error) {
      if (mounted) setState(() => _message = error.message);
    } on AuthException catch (error) {
      if (mounted) {
        setState(
          () => _message = error.code == 'invalid_credentials'
              ? 'Supabase rechazó el correo o la contraseña de la cuenta médica. Comprueba esos datos en Iniciar sesión antes de vincular la tarjeta.'
              : 'No se pudo verificar la cuenta. Revisa el correo, la contraseña y la conexión.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'No se pudo guardar la vinculación. Revisa la conexión y los permisos de tu cuenta.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Acceso con tarjeta NFC')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.nfc, size: 48),
                  const SizedBox(height: 16),
                  const Text(
                    'Vincula una tarjeta a tu cuenta médica',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Ingresa tu contraseña para autorizar el acceso en esta computadora. '
                    'Podrás elegir entrar con contraseña o con tu tarjeta.',
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _email,
                    enabled: !_busy,
                    decoration: const InputDecoration(
                      labelText: 'Correo del médico',
                    ),
                    validator: (value) => value?.contains('@') == true
                        ? null
                        : 'Escribe el correo de la cuenta.',
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _password,
                    enabled: !_busy,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(
                      labelText: 'Contraseña de la cuenta',
                      helperText:
                          'No se guarda en la tarjeta ni en el puente NFC.',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _uid,
                    enabled: !_busy,
                    decoration: const InputDecoration(
                      labelText: 'UID de la tarjeta',
                    ),
                    validator: (value) =>
                        RegExp(r'^(?:[0-9A-Fa-f]{2}){2,20}$').hasMatch(
                          (value ?? '').replaceAll(RegExp(r'[\s:-]'), ''),
                        )
                        ? null
                        : 'UID hexadecimal inválido.',
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Conexión con NFC Bridge',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'En el puente abre Teléfono NFC e inicia la recepción. '
                    'Copia la API key de la pestaña Panel; es diferente de la clave del teléfono.',
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _fillFromBridge(),
                    icon: const Icon(Icons.settings_input_component),
                    label: const Text('Cargar datos del puente'),
                  ),
                  TextFormField(
                    controller: _port,
                    enabled: !_busy,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Puerto de API local',
                      helperText:
                          'Puedes escribir 8765 o http://127.0.0.1:8765.',
                    ),
                    validator: (value) {
                      return parseNfcBridgePort(value ?? '') != null
                          ? null
                          : 'Puerto inválido.';
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _key,
                    enabled: !_busy,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(
                      labelText: 'API key del puente',
                    ),
                    validator: (value) => value?.trim().isNotEmpty == true
                        ? null
                        : 'Copia la API key de NFC Bridge.',
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _connect(),
                    icon: const Icon(Icons.cable),
                    label: const Text('Comprobar conexión'),
                  ),
                  if (_message != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(_message!),
                    ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _connect(pair: true),
                    icon: const Icon(Icons.link),
                    label: Text(_busy ? 'Procesando…' : 'Guardar vinculación'),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Acceso de prototipo: el UID identifica la tarjeta y puede copiarse. '
                    'Úsalo en una computadora y una red de confianza. Cerrar sesión por completo '
                    'requiere volver a ingresar con contraseña.',
                  ),
                  if (_access.canLock &&
                      !_access.locked &&
                      !_access.awaitingEntry)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              try {
                                await _access.forget();
                                if (context.mounted) {
                                  Navigator.of(context).pop();
                                }
                              } catch (_) {
                                if (mounted) {
                                  setState(
                                    () => _message =
                                        'No se pudo quitar la vinculación.',
                                  );
                                }
                              }
                            },
                      child: const Text(
                        'Quitar vinculación de esta computadora',
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class NfcLockPage extends StatefulWidget {
  const NfcLockPage({super.key});
  @override
  State<NfcLockPage> createState() => _NfcLockPageState();
}

class _NfcLockPageState extends State<NfcLockPage> {
  final _access = NfcAccessController.instance;
  @override
  void initState() {
    super.initState();
    _access.startListening();
  }

  @override
  void dispose() {
    _access.stopListening();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('CRIPH · Acceso con tarjeta')),
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListenableBuilder(
            listenable: _access,
            builder: (context, _) => Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.nfc, size: 64),
                    const SizedBox(height: 16),
                    const Text(
                      'Acerca tu tarjeta NFC',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(_access.email),
                    const SizedBox(height: 24),
                    Text(_access.message, textAlign: TextAlign.center),
                    if (_access.lastUid != null) ...[
                      const SizedBox(height: 12),
                      Text('UID recibido: ${_access.lastUid}'),
                      if (_access.lastReceipt != null)
                        Text(_access.lastReceipt!, textAlign: TextAlign.center),
                    ],
                    const SizedBox(height: 24),
                    OutlinedButton.icon(
                      onPressed: () async {
                        _access.showLoginChoices();
                      },
                      icon: const Icon(Icons.password),
                      label: const Text('Entrar con correo y contraseña'),
                    ),
                    TextButton(
                      onPressed: () async {
                        _access.stopListening();
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const NfcAccessPage(),
                          ),
                        );
                        if (mounted) _access.startListening();
                      },
                      child: const Text('Configurar conexión o tarjeta'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
