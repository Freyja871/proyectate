import 'package:supabase_flutter/supabase_flutter.dart';

class NfcReplacementRepository {
  NfcReplacementRepository(this.client);
  final SupabaseClient client;
  Future<Map<String, dynamic>?> pending() async {
    final value = await client.rpc('nfc_cambio_pendiente');
    return value == null ? null : Map<String, dynamic>.from(value as Map);
  }

  Future<void> authorize(
    String organization,
    String patient,
    String email,
  ) async {
    await client.rpc(
      'admin_autorizar_cambio_nfc',
      params: {
        'p_org': organization,
        'p_paciente': patient,
        'p_correo': email.trim(),
      },
    );
  }

  Future<bool> verify(String uid) async =>
      await client.rpc('nfc_verificar_tarjeta', params: {'p_uid': uid}) == true;
  Future<void> replace(String request, String previous, String next) async {
    await client.rpc(
      'nfc_sustituir_tarjeta',
      params: {'p_solicitud': request, 'p_anterior': previous, 'p_nueva': next},
    );
  }

  static String message(Object error) {
    if (error is PostgrestException) {
      if (error.code == '23505')
        return 'Esta tarjeta ya está vinculada a otra cuenta. Utiliza otra.';
      if (error.code == 'PGRST202' || error.code == '42883')
        return 'El servicio de cambio NFC todavía no está habilitado.';
      if (error.code == 'P0001' || error.code == '42501') return error.message;
    }
    return 'No se pudo completar la operación. Revisa tu conexión e intenta de nuevo.';
  }
}
