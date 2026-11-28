import 'dart:math';
import 'package:supabase_flutter/supabase_flutter.dart';

enum StaffRegistrationRole {
  doctor('medico', 'Médico'),
  nursing('enfermeria', 'Enfermería');

  const StaffRegistrationRole(this.code, this.label);
  final String code, label;
}

class StaffRegistrationFailure implements Exception {
  const StaffRegistrationFailure(
    this.message, {
    this.allowCredentialsEdit = false,
  });
  final String message;
  final bool allowCredentialsEdit;
}

class StaffRegistrationRepository {
  StaffRegistrationRepository(this.client);
  final SupabaseClient client;
  static String requestId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Future<void> create({
    required String requestId,
    required String organizationId,
    required StaffRegistrationRole role,
    required String fullName,
    required String email,
    required String employeeNumber,
    required String password,
    String? license,
    String? specialty,
  }) async {
    try {
      if (client.auth.currentSession?.isExpired == true)
        await client.auth.refreshSession();
      final response = await client.functions
          .invoke(
            'admin-staff-accounts',
            body: {
              'requestId': requestId,
              'organizationId': organizationId,
              'role': role.code,
              'fullName': fullName.trim(),
              'email': email.trim().toLowerCase(),
              'employeeNumber': employeeNumber.trim(),
              'password': password,
              'license': license?.trim(),
              'specialty': specialty?.trim(),
            },
          )
          .timeout(const Duration(seconds: 40));
      if (response.data is! Map || response.data['created'] != true)
        throw const StaffRegistrationFailure(
          'El servidor no confirmó el registro. Reintenta.',
        );
    } on FunctionException catch (error) {
      final data = error.details;
      throw StaffRegistrationFailure(
        data is Map && data['error'] is String
            ? data['error'] as String
            : 'No se pudo registrar el personal.',
        allowCredentialsEdit:
            data is Map && data['allow_credentials_edit'] == true,
      );
    } on StaffRegistrationFailure {
      rethrow;
    } catch (_) {
      throw const StaffRegistrationFailure(
        'No se pudo confirmar el registro. Revisa la conexión y reintenta con los mismos datos de acceso.',
      );
    }
  }
}
