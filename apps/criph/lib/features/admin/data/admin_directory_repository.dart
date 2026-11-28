import 'package:supabase_flutter/supabase_flutter.dart';

const adminRoleLabels = <String, String>{
  'paciente': 'Paciente',
  'medico': 'Médico',
  'enfermeria': 'Enfermería',
  'admin': 'Administración',
  'recepcion': 'Recepción',
  'laboratorio': 'Laboratorio',
};

class AdminDirectoryProfile {
  AdminDirectoryProfile.fromJson(Map<String, dynamic> row)
    : id = row['perfil_id'] as String,
      patientId = row['paciente_id'] as String?,
      name = row['nombre_completo'] as String? ?? '',
      email = row['correo'] as String? ?? '',
      role = row['rol'] as String? ?? '',
      employeeNumber = row['numero_empleado'] as String? ?? '',
      license = row['cedula_profesional'] as String? ?? '',
      specialty = row['especialidad'] as String? ?? '',
      active = row['activa'] == true,
      hasAccount = row['tiene_cuenta'] == true,
      pending = row['cuenta_pendiente'] == true,
      curp = row['curp'] as String? ?? '',
      birthDate = row['fecha_nacimiento'] as String?,
      bloodType = row['tipo_sangre'] as String?;
  final String id, name, email, role, employeeNumber, license, specialty, curp;
  final String? patientId, birthDate, bloodType;
  final bool active, hasAccount, pending;
  bool get isPatient => role == 'paciente';
  bool get canManagePatient => isPatient && patientId != null && active;
  String get roleLabel => adminRoleLabels[role] ?? role;
  Map<String, dynamic> asPatient() => {
    'id': patientId,
    'nombre': name,
    'apellidos': '',
  };
}

class AdminDirectoryPage {
  const AdminDirectoryPage(this.items, this.total);
  final List<AdminDirectoryProfile> items;
  final int total;
}

class AdminDirectoryFailure implements Exception {
  const AdminDirectoryFailure(this.message);
  final String message;
}

class AdminDirectoryRepository {
  AdminDirectoryRepository(this.client);
  final SupabaseClient client;
  Future<AdminDirectoryPage> load({
    required String organization,
    String query = '',
    String? role,
    bool? active,
    int offset = 0,
    int limit = 50,
  }) async {
    try {
      final reply = await client.rpc(
        'admin_listar_perfiles',
        params: {
          'p_org': organization,
          'p_busqueda': query.trim(),
          'p_rol': role,
          'p_activa': active,
          'p_limite': limit,
          'p_desde': offset,
        },
      );
      if (reply is! Map || reply['items'] is! List || reply['total'] is! num)
        throw const AdminDirectoryFailure(
          'El servidor no confirmó la lista de perfiles.',
        );
      return AdminDirectoryPage(
        (reply['items'] as List)
            .map(
              (row) => AdminDirectoryProfile.fromJson(
                Map<String, dynamic>.from(row as Map),
              ),
            )
            .toList(),
        (reply['total'] as num).toInt(),
      );
    } on PostgrestException catch (error) {
      throw AdminDirectoryFailure(
        error.code == '42501'
            ? 'Se requiere administración activa en esta organización.'
            : error.code == 'PGRST202' || error.code == '42883'
            ? 'El directorio todavía no está habilitado en el servidor.'
            : 'No se pudo cargar el directorio. Revisa la conexión y vuelve a intentar.',
      );
    } on AdminDirectoryFailure {
      rethrow;
    } catch (_) {
      throw const AdminDirectoryFailure(
        'No se pudo cargar el directorio. Revisa la conexión y vuelve a intentar.',
      );
    }
  }
}
