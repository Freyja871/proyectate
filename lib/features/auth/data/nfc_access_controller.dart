import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/supabase_config.dart';
import 'nfc_bridge_client.dart';
import 'password_sign_in.dart';
import 'secure_session_storage.dart';

/// NFC reopens an authenticated local session. It never grants a database role.
class NfcAccessController extends ChangeNotifier {
  NfcAccessController._();
  static final instance = NfcAccessController._();
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
  static const suggestedUid = '7083658E3F2004';
  static const suggestedEmail = 'aswattsonp@gmail.com';
  String get _storageKey => 'criph.nfc.${Uri.parse(SupabaseConfig.url).host}';

  Map<String, dynamic>? _binding;
  bool locked = false;
  bool awaitingEntry = false;
  bool pairing = false;
  String message = 'Acerca tu tarjeta al lector.';
  String? lastUid;
  String? lastReceipt;
  NfcBridgeClient? _bridge;
  Timer? _timer;
  int _generation = 0;
  int? _cursor;
  String? _bridgeSession;
  bool _polling = false;

  SupabaseClient get _supabase => Supabase.instance.client;
  bool get paired => _binding != null;
  String get email => _binding?['email'] as String? ?? suggestedEmail;
  String get uid => _binding?['uid'] as String? ?? suggestedUid;
  int get port => _binding?['port'] as int? ?? 8765;
  String get apiKey => _binding?['apiKey'] as String? ?? '';
  String? get organizationId =>
      canLock ? (_binding?['organizationId'] as String?) : null;
  bool get canLock =>
      supported &&
      paired &&
      _binding?['userId'] == _supabase.auth.currentUser?.id;

  Future<void> initialize() async {
    if (!supported) return;
    final saved = await SecureSessionStorage.vault.read(key: _storageKey);
    if (saved != null) {
      final binding = jsonDecode(saved) as Map<String, dynamic>;
      if (binding['userId'] is! String ||
          binding['organizationId'] is! String ||
          binding['uid'] is! String ||
          binding['port'] is! int ||
          binding['apiKey'] is! String ||
          binding['email'] is! String) {
        throw const FormatException(
          'La vinculación NFC guardada no es válida.',
        );
      }
      _binding = binding;
    }
    // A missing card binding must never gate a regular Supabase session.
    awaitingEntry = canLock;
    locked = false;
    _supabase.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.signedOut) {
        locked = false;
        awaitingEntry = false;
        stopListening();
        notifyListeners();
      }
    });
  }

  Future<String> checkBridge(int port, String apiKey) async {
    final client = NfcBridgeClient(port: port, apiKey: apiKey);
    try {
      final health = await client.health();
      if (health['status'] != 'ok' || health['sessionId'] is! String) {
        throw const NfcBridgeException(
          'Actualiza NFC Bridge a la versión nueva.',
        );
      }
      return 'Conectado con ${health['bridgeName'] ?? 'NFC Bridge'}. '
          '${health['scanning'] == true ? 'Lector activo.' : 'Activa la recepción del teléfono o el lector USB.'}';
    } finally {
      client.close();
    }
  }

  Future<void> pair({
    required String email,
    required String password,
    required String uid,
    required int port,
    required String apiKey,
  }) async {
    final normalizedUid = uid.replaceAll(RegExp(r'[\s:-]'), '').toUpperCase();
    if (!supported ||
        !RegExp(r'^(?:[0-9A-F]{2}){2,20}$').hasMatch(normalizedUid)) {
      throw const NfcBridgeException('Escribe un UID hexadecimal válido.');
    }
    if (password.isEmpty) {
      throw const NfcBridgeException(
        'Escribe la contraseña de la cuenta para autorizar la vinculación.',
      );
    }
    await checkBridge(port, apiKey);
    pairing = true;
    stopListening();
    notifyListeners();
    try {
      final result = await signInCriphWithPassword(
        email: email,
        password: password,
      );
      final user = result.user;
      if (user == null || result.session == null) {
        throw const NfcBridgeException('No se pudo verificar la cuenta.');
      }
      final membership = await _supabase
          .from('membresias')
          .select('organizacion_id')
          .eq('usuario_id', user.id)
          .eq('activa', true)
          .eq('rol', 'medico')
          .limit(1)
          .maybeSingle();
      if (membership == null) {
        await _supabase.auth.signOut();
        throw const NfcBridgeException(
          'Esta cuenta no tiene una membresía activa de médico.',
        );
      }
      final binding = <String, dynamic>{
        'userId': user.id,
        'email': user.email,
        'uid': normalizedUid,
        'organizationId': membership['organizacion_id'],
        'port': port,
        'apiKey': apiKey.trim(),
      };
      // Only session tokens and connection settings are persisted, never passwords.
      await SecureSessionStorage.vault.write(
        key: _storageKey,
        value: jsonEncode(binding),
      );
      _binding = binding;
      locked = false;
      awaitingEntry = true;
      message =
          'Tarjeta vinculada. Pulsa Iniciar con NFC cuando quieras usarla.';
    } finally {
      pairing = false;
      notifyListeners();
    }
  }

  void lock() {
    if (!canLock) return;
    locked = true;
    awaitingEntry = true;
    lastUid = null;
    lastReceipt = null;
    message = 'Acceso bloqueado. Acerca tu tarjeta para continuar.';
    notifyListeners();
  }

  void passwordAuthenticated() {
    locked = false;
    awaitingEntry = false;
    stopListening();
    notifyListeners();
  }

  void showLoginChoices() {
    locked = false;
    awaitingEntry = true;
    stopListening();
    notifyListeners();
  }

  void beginNfcLogin() {
    if (!paired) {
      throw const NfcBridgeException(
        'Primero abre Configurar NFC y vincula tu cuenta con la tarjeta.',
      );
    }
    if (!canLock) {
      throw const NfcBridgeException(
        'La tarjeta no tiene una sesión activa en esta computadora. Ingresa con correo y contraseña para reactivarla.',
      );
    }
    lock();
  }

  Future<void> forget() async {
    if (locked || awaitingEntry || pairing || !canLock) {
      throw const NfcBridgeException(
        'Inicia sesión antes de quitar la vinculación.',
      );
    }
    await SecureSessionStorage.vault.delete(key: _storageKey);
    _binding = null;
    locked = false;
    stopListening();
    notifyListeners();
  }

  void startListening() {
    stopListening();
    if (!locked || !canLock) return;
    _bridge = NfcBridgeClient(port: port, apiKey: apiKey);
    final generation = _generation;
    _timer = Timer.periodic(
      const Duration(milliseconds: 800),
      (_) => _poll(generation),
    );
    unawaited(_poll(generation));
  }

  void stopListening() {
    _generation++;
    _timer?.cancel();
    _timer = null;
    _bridge?.close();
    _bridge = null;
    _cursor = null;
    _bridgeSession = null;
    _polling = false;
  }

  Future<void> _poll(int generation) async {
    if (_polling || _bridge == null || !locked || generation != _generation) {
      return;
    }
    _polling = true;
    try {
      final data = await _bridge!.scans(_cursor ?? 0);
      if (generation != _generation) return;
      final sequence = data['latestSequence'];
      final session = data['sessionId'];
      if (sequence is! int || session is! String || data['items'] is! List) {
        throw const NfcBridgeException(
          'Actualiza NFC Bridge para usar el acceso por tarjeta.',
        );
      }
      // Establish a fresh cursor on connect/reconnect/restart. Never reuse a cached scan.
      if (_cursor == null || session != _bridgeSession || sequence < _cursor!) {
        _cursor = sequence;
        _bridgeSession = session;
        message = 'Puente conectado. Acerca la tarjeta ahora.';
        notifyListeners();
        return;
      }
      final previous = _cursor!;
      _cursor = sequence;
      for (final item in data['items'] as List) {
        if (item is! Map ||
            item['sequence'] is! int ||
            (item['sequence'] as int) <= previous) {
          continue;
        }
        final readAt = DateTime.tryParse(
          item['scannedAtUtc']?.toString() ?? '',
        );
        if (readAt == null) continue;
        final age = DateTime.now().toUtc().difference(readAt.toUtc());
        if (age.isNegative || age > const Duration(seconds: 10)) continue;
        lastUid = item['uid']?.toString().toUpperCase();
        lastReceipt = 'Lectura #${item['sequence']} · ${item['readerName']}';
        if (lastUid != uid) {
          message = 'Esta tarjeta no está vinculada a la cuenta.';
          notifyListeners();
          continue;
        }
        message = 'Tarjeta reconocida. Verificando el acceso del médico…';
        notifyListeners();
        final user = (await _supabase.auth.getUser()).user;
        if (user?.id != _binding?['userId']) {
          throw const NfcBridgeException(
            'La sesión cambió. Ingresa nuevamente con tu contraseña.',
          );
        }
        final membership = await _supabase
            .from('membresias')
            .select('organizacion_id')
            .eq('usuario_id', user!.id)
            .eq('organizacion_id', _binding!['organizationId'] as String)
            .eq('rol', 'medico')
            .eq('activa', true)
            .limit(1)
            .maybeSingle();
        if (generation != _generation || !locked) return;
        if (membership == null) {
          throw const NfcBridgeException(
            'La cuenta ya no tiene acceso activo como médico.',
          );
        }
        locked = false;
        awaitingEntry = false;
        stopListening();
        message = 'Acceso autorizado.';
        notifyListeners();
        return;
      }
    } on AuthException {
      if (generation == _generation) {
        message = 'La sesión venció. Ingresa de nuevo con tu contraseña.';
        notifyListeners();
      }
    } catch (error) {
      if (generation == _generation) {
        // A reconnect must discard any scans that arrived while disconnected.
        _cursor = null;
        message = error is NfcBridgeException
            ? error.message
            : 'No se pudo verificar el acceso. Revisa internet y vuelve a acercar la tarjeta.';
        notifyListeners();
      }
    } finally {
      if (generation == _generation) _polling = false;
    }
  }
}
