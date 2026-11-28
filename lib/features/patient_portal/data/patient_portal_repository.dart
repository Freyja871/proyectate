import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/patient_portal_data.dart';

class PatientPortalException implements Exception {
  final String message;
  const PatientPortalException(this.message);
  @override
  String toString() => message;
}

/// The server resolves the patient from auth.uid() and the active membership.
/// No client-supplied patient ID or email is used to authorize record access.
class PatientPortalRepository {
  final SupabaseClient _client;
  PatientPortalRepository(this._client);

  Future<PatientPortalData> loadPatientPortalData({
    required String organizationId,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const PatientPortalException(
        'Tu sesión terminó. Vuelve a iniciar sesión.',
      );
    }
    try {
      final result = await _client.rpc(
        'paciente_leer_portal',
        params: {'p_organizacion_id': organizationId},
      );
      if (_client.auth.currentUser?.id != userId) {
        throw const PatientPortalException(
          'La cuenta cambió. Vuelve a abrir el portal.',
        );
      }
      if (result is! Map) throw const FormatException();
      final data = PatientPortalData.fromJson(
        Map<String, dynamic>.from(result),
      );
      if (data.patient.organizationId != organizationId) {
        throw const FormatException();
      }
      return data;
    } on PostgrestException catch (error) {
      if (error.message.contains('PORTAL_SIN_VINCULO')) {
        throw const PatientPortalException(
          'Tu cuenta todavía no tiene un expediente vinculado. Solicita a administración que vincule tu correo con tu expediente.',
        );
      }
      if (error.code == 'PGRST202' || error.code == '42883') {
        throw const PatientPortalException(
          'El portal de pacientes todavía no está habilitado en el servidor. Contacta a administración.',
        );
      }
      if (error.code == '42501') {
        throw const PatientPortalException(
          'No tienes acceso activo a este expediente. Contacta a administración.',
        );
      }
      rethrow;
    } on FormatException {
      throw const PatientPortalException(
        'El servidor devolvió datos incompletos. Contacta a administración.',
      );
    }
  }
}
