import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../../core/widgets/full_width_scroll.dart';

class NfcRemoteApi {
  final _client = http.Client();
  Future<Map<String, dynamic>> call(
    String action,
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _client
          .post(
            Uri.parse('${SupabaseConfig.url}/functions/v1/nfc-pc-login'),
            headers: {
              'apikey': SupabaseConfig.publishableKey,
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'action': action, ...payload}),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 404) {
        throw StateError(
          'Administración debe activar el acceso NFC remoto en el servidor.',
        );
      }
      final data = jsonDecode(response.body);
      if (response.statusCode != 200) {
        throw StateError(
          data is Map
              ? data['error']?.toString() ??
                    'No se pudo completar la solicitud.'
              : 'No se pudo completar la solicitud.',
        );
      }
      return data is Map ? Map<String, dynamic>.from(data) : {};
    } on StateError {
      rethrow;
    } catch (_) {
      throw StateError(
        'No se pudo conectar. Revisa internet e intenta de nuevo.',
      );
    }
  }

  void close() => _client.close();
}

class NfcRemoteLoginPage extends StatefulWidget {
  const NfcRemoteLoginPage({super.key, this.email = '', this.api});
  final String email;
  final NfcRemoteApi? api;
  @override
  State<NfcRemoteLoginPage> createState() => _NfcRemoteLoginPageState();
}

class _NfcRemoteLoginPageState extends State<NfcRemoteLoginPage> {
  late final _api = widget.api ?? NfcRemoteApi();
  late final _email = TextEditingController(text: widget.email);
  String? _id, _secret, _code, _error;
  String _message =
      'Abre Mi tarjeta NFC en tu celular e inicia sesión con la misma cuenta.';
  bool _busy = false,
      _polling = false,
      _cancelled = false,
      _done = false,
      _finishing = false;
  int _generation = 0;
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    if (widget.email.trim().isNotEmpty) _start();
  }

  Map<String, dynamic> get _proof => {'id': _id, 'secret': _secret};
  Future<void> _start() async {
    if (_busy) return;
    final email = _email.text.trim().toLowerCase();
    if (!email.contains('@')) {
      setState(() => _error = 'Escribe el correo de tu cuenta.');
      return;
    }
    _timer?.cancel();
    final generation = ++_generation;
    final previous = _id == null ? null : Map<String, dynamic>.from(_proof);
    setState(() {
      _busy = true;
      _error = null;
      _id = null;
      _code = null;
      _cancelled = false;
      _polling = false;
    });
    try {
      if (previous != null) await _api.call('cancel', previous);
      final secret = List.generate(
        32,
        (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      final data = await _api.call('create', {
        'email': email,
        'secret': secret,
      });
      if (!mounted || generation != _generation) return;
      if (data['id'] is! String || data['codigo'] is! String) {
        throw StateError('El servidor no confirmó la solicitud.');
      }
      _id = data['id'];
      _secret = secret;
      _code = data['codigo'];
      _message =
          'Abre la app del celular. Cambiará a lectura cuando reciba esta solicitud. Comprueba que muestre este mismo código.';
      _timer = Timer.periodic(
        const Duration(seconds: 2),
        (_) => _poll(generation),
      );
    } catch (e) {
      if (mounted && generation == _generation) {
        setState(
          () => _error = e is StateError
              ? e.message.toString()
              : 'No se pudo iniciar el acceso.',
        );
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  Future<void> _poll(int generation) async {
    if (_polling || _id == null || generation != _generation || _done) return;
    _polling = true;
    try {
      final data = await _api.call('status', _proof);
      if (!mounted || generation != _generation) return;
      final status = data['estado'];
      if (status == 'aprobada') {
        _timer?.cancel();
        setState(() {
          _busy = true;
          _message = 'Tarjeta autorizada. Abriendo tu sesión…';
        });
        final reply = await _api.call('redeem', _proof);
        if (!mounted || generation != _generation) return;
        final token = reply['token_hash'];
        if (token is! String) {
          throw StateError('No se pudo autorizar la sesión.');
        }
        _finishing = true;
        final result = await Supabase.instance.client.auth.verifyOTP(
          tokenHash: token,
          type: OtpType.email,
        );
        if (result.session == null) {
          throw StateError('No se pudo abrir la sesión.');
        }
        _done = true;
        if (mounted) Navigator.pop(context, true);
        return;
      }
      if (status == 'cancelada' ||
          status == 'consumida' ||
          status == 'vencida') {
        _timer?.cancel();
        _id = null;
        setState(
          () => _message = status == 'vencida'
              ? 'La solicitud venció. Puedes reintentar.'
              : 'La solicitud terminó. Puedes iniciar otro intento.',
        );
      } else {
        setState(
          () => _message = data['celular_abierto'] == true
              ? 'Celular conectado. Acerca la tarjeta y confirma en el celular que los códigos coinciden.'
              : 'Esperando al celular. Abre Mi tarjeta NFC e inicia sesión con este correo.',
        );
      }
    } catch (e) {
      if (mounted && generation == _generation) {
        setState(() {
          _error = e is StateError
              ? e.message.toString()
              : 'No se pudo verificar el acceso. Reintenta.';
          _busy = false;
          _finishing = false;
        });
      }
    } finally {
      if (generation == _generation) _polling = false;
    }
  }

  Future<void> _cancel() async {
    if (_cancelled || _finishing) return;
    _timer?.cancel();
    _generation++;
    _cancelled = true;
    final proof = _id == null ? null : Map<String, dynamic>.from(_proof);
    setState(() => _busy = true);
    try {
      if (proof != null) await _api.call('cancel', proof);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No se confirmó la cancelación en el servidor. La solicitud vence en dos minutos.',
        );
      }
    }
    if (mounted) Navigator.pop(context, false);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _generation++;
    if (!_done && !_cancelled && _id != null) {
      unawaited(
        _api
            .call('cancel', Map<String, dynamic>.from(_proof))
            .catchError((_) => <String, dynamic>{})
            .whenComplete(_api.close),
      );
    } else {
      _api.close();
    }
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Iniciar con NFC')),
      body: FullWidthScroll(
        maxWidth: 520,
        centerVertically: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.phone_android_rounded, size: 64),
            const SizedBox(height: 20),
            Text(
              'Usa tu celular como lector',
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _email,
              enabled: !_busy && _id == null,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Correo de tu cuenta',
              ),
            ),
            const SizedBox(height: 20),
            if (_code != null) ...[
              const Text(
                'Comprueba este código en el celular',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              SelectableText(
                _code!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 4,
                ),
              ),
              const SizedBox(height: 16),
            ],
            Semantics(
              liveRegion: true,
              child: Text(_message, textAlign: TextAlign.center),
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(16),
                child: LinearProgressIndicator(),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(_error!, textAlign: TextAlign.center),
              ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _busy ? null : _start,
              icon: const Icon(Icons.refresh),
              label: Text(
                _code == null
                    ? 'Solicitar lectura en el celular'
                    : 'Volver a intentar',
              ),
            ),
            TextButton(
              onPressed: _done || _finishing || _cancelled ? null : _cancel,
              child: const Text('Cancelar proceso'),
            ),
            const SizedBox(height: 12),
            const Text(
              'La app del celular debe estar abierta. Reintentar envía una nueva solicitud; no abre una app que está cerrada.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    ),
  );
}
