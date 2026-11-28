import 'package:supabase_flutter/supabase_flutter.dart';

class PatientActivationRepository {
  PatientActivationRepository(this.client);
  final SupabaseClient client;

  Future<Map<String, dynamic>> status(
    String organizationId,
    String patientId,
  ) async {
    final result = await client.rpc(
      'portal_invitacion_estado',
      params: {'p_org': organizationId, 'p_paciente': patientId},
    );
    return Map<String, dynamic>.from(result as Map);
  }

  Future<Map<String, dynamic>> temporaryAccess(
    String organizationId,
    String patientId,
    String email,
  ) => _request({
    'action': 'create',
    'organizationId': organizationId,
    'patientId': patientId,
    'email': email.trim().toLowerCase(),
  });

  Future<void> complete(String password) async {
    await _request({'action': 'complete', 'password': password});
  }

  Future<Map<String, dynamic>> _request(Map<String, dynamic> body) async {
    try {
      if (client.auth.currentSession?.isExpired == true) {
        await client.auth.refreshSession();
      }
      final reply = await client.functions
          .invoke('patient-activation', body: body)
          .timeout(const Duration(seconds: 30));
      final data = Map<String, dynamic>.from(reply.data as Map);
      if (data['error'] is String) {
        throw ActivationFailure(data['error'] as String);
      }
      return data;
    } on FunctionException catch (error) {
      final details = error.details;
      throw ActivationFailure(
        details is Map && details['error'] is String
            ? details['error'] as String
            : 'No se pudo completar la activación.',
      );
    }
  }
}

class ActivationFailure implements Exception {
  const ActivationFailure(this.message);
  final String message;
}
