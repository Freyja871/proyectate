import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:aprendiendo_flutter/features/nfc/domain/nfc_models.dart';

abstract interface class NfcAccountRepository {
  Future<NfcCard> card();
  Future<NfcCard> link(String uid);
  Future<bool> verify(String uid);
  Future<PcAccessRequest?> pendingPc();
  Future<void> approvePc(String requestId, String uid);
  Future<void> rejectPc(String requestId);
}

class SupabaseNfcAccountRepository implements NfcAccountRepository {
  SupabaseNfcAccountRepository(this.client);
  final SupabaseClient client;

  Future<dynamic> _rpc(String name, [Map<String, dynamic>? params]) async {
    try {
      return await client.rpc(name, params: params);
    } on PostgrestException catch (error) {
      if (error.code == 'PGRST202' || error.code == '42883') {
        throw const NfcFailure(
          'El servicio NFC aún no está activado. Puedes entrar con contraseña.',
        );
      }
      if (error.code == '42501') {
        throw const NfcFailure(
          'NFC es exclusivo para pacientes con acceso activo. Ingresa con contraseña.',
          accessDenied: true,
        );
      }
      if (error.code == '23505') {
        throw const NfcFailure(
          'La cuenta o la tarjeta ya tiene una vinculación. No se ha sustituido ninguna tarjeta.',
        );
      }
      throw const NfcFailure(
        'No se pudo completar la operación NFC. Comprueba tu conexión e intenta de nuevo.',
      );
    } on AuthException {
      throw const NfcFailure(
        'Tu sesión terminó. Inicia sesión con contraseña.',
        accessDenied: true,
      );
    } catch (_) {
      throw const NfcFailure(
        'No se pudo conectar con el servicio NFC. Intenta de nuevo.',
      );
    }
  }

  NfcCard _card(dynamic data) {
    if (data is! Map || data['vinculada'] is! bool) {
      throw const NfcFailure(
        'El servidor no confirmó el estado de tu tarjeta.',
      );
    }
    return NfcCard(
      linked: data['vinculada'] == true,
      lastDigits: data['uid_final'] as String? ?? '',
    );
  }

  @override
  Future<NfcCard> card() async => _card(await _rpc('nfc_mi_tarjeta'));
  @override
  Future<NfcCard> link(String uid) async =>
      _card(await _rpc('nfc_vincular_tarjeta', {'p_uid': uid}));
  @override
  Future<bool> verify(String uid) async =>
      await _rpc('nfc_verificar_tarjeta', {'p_uid': uid}) == true;

  @override
  Future<PcAccessRequest?> pendingPc() async {
    final data = await _rpc('nfc_movil_pendiente');
    if (data is! Map || data['id'] == null) return null;
    final expiresAt = DateTime.tryParse(data['vence_en']?.toString() ?? '');
    if (data['id'] is! String ||
        data['codigo'] is! String ||
        expiresAt == null) {
      throw const NfcFailure('El servidor no confirmó la solicitud de la PC.');
    }
    return PcAccessRequest(
      id: data['id'] as String,
      code: data['codigo'] as String,
      expiresAt: expiresAt,
    );
  }

  @override
  Future<void> approvePc(String requestId, String uid) async {
    if (await _rpc('nfc_movil_aprobar', {'p_id': requestId, 'p_uid': uid}) !=
        true) {
      throw const NfcFailure(
        'La solicitud terminó. Inicia otro intento en la PC.',
      );
    }
  }

  @override
  Future<void> rejectPc(String requestId) async {
    await _rpc('nfc_movil_rechazar', {'p_id': requestId});
  }
}
