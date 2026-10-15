import 'package:supabase_flutter/supabase_flutter.dart';

class PatientPanel1Data {
  final String id;
  final String curp;
  final String name;
  final String surnames;
  final DateTime? birthDate;
  final String? biologicalSex;
  final String? bloodType;
  final List<String> allergies;
  final String emergencyName;
  final String emergencyRelationship;
  final String emergencyPhone;

  const PatientPanel1Data({
    required this.id,
    required this.curp,
    required this.name,
    required this.surnames,
    required this.birthDate,
    required this.biologicalSex,
    required this.bloodType,
    required this.allergies,
    required this.emergencyName,
    required this.emergencyRelationship,
    required this.emergencyPhone,
  });
}

class AdminPatientRepository {
  final SupabaseClient _client;

  AdminPatientRepository(this._client);

  Future<String> getOrganizationId() async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('La sesión ya no está activa.');

    // A user can belong to more than one organization. Resolve the active
    // admin membership specifically so the RPC receives the matching org id.
    final row = await _client
        .from('membresias')
        .select('organizacion_id')
        .eq('usuario_id', user.id)
        .eq('activa', true)
        .eq('rol', 'admin')
        .limit(1)
        .maybeSingle();
    final organizationId = row?['organizacion_id'] as String?;
    if (organizationId == null) {
      throw Exception('Tu usuario no tiene una membresía activa con rol admin.');
    }
    return organizationId;
  }

  Future<List<Map<String, dynamic>>> listPatients({
    required String organizationId,
    String query = '',
  }) async {
    final cleaned = query.trim().replaceAll('%', '').replaceAll('_', ' ');
    if (cleaned.length >= 2) {
      final words = cleaned.split(RegExp(r'\s+')).where((word) => word.isNotEmpty);
      final requests = <Future<List<Map<String, dynamic>>>>[
        _searchColumn(
          organizationId: organizationId,
          field: 'curp',
          pattern: '%${cleaned.toUpperCase()}%',
        ),
      ];
      for (final word in words.take(3)) {
        requests.addAll([
          _searchColumn(
            organizationId: organizationId,
            field: 'nombre',
            pattern: '%$word%',
          ),
          _searchColumn(
            organizationId: organizationId,
            field: 'apellidos',
            pattern: '%$word%',
          ),
        ]);
      }
      final rows = await Future.wait(requests);
      final byId = <String, Map<String, dynamic>>{};
      for (final result in rows) {
        for (final patient in result) {
          byId[patient['id'] as String] = patient;
        }
      }
      return byId.values.toList()
        ..sort((a, b) => _patientName(a).compareTo(_patientName(b)));
    }

    final rows = await _client
        .from('pacientes')
        .select('id, curp, nombre, apellidos, fecha_nacimiento, tipo_sangre')
        .eq('organizacion_id', organizationId)
        .eq('activo', true)
        .order('nombre')
        .limit(100);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> _searchColumn({
    required String organizationId,
    required String field,
    required String pattern,
  }) async {
    final rows = await _client
        .from('pacientes')
        .select('id, curp, nombre, apellidos, fecha_nacimiento, tipo_sangre')
        .eq('organizacion_id', organizationId)
        .eq('activo', true)
        .ilike(field, pattern)
        .limit(30);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<PatientPanel1Data> loadPanel1({
    required String organizationId,
    required String patientId,
  }) async {
    final patient = await _client
        .from('pacientes')
        .select(
          'id, curp, nombre, apellidos, fecha_nacimiento, sexo_biologico, tipo_sangre',
        )
        .eq('organizacion_id', organizationId)
        .eq('id', patientId)
        .single();
    final rows = await Future.wait([
      _client
          .from('alergias_pacientes')
          .select('sustancia')
          .eq('organizacion_id', organizationId)
          .eq('paciente_id', patientId)
          .eq('activa', true),
      _client
          .from('contactos_emergencia')
          .select('nombre, parentesco, telefono')
          .eq('organizacion_id', organizationId)
          .eq('paciente_id', patientId)
          .order('prioridad')
          .limit(1),
    ]);
    final allergies = List<Map<String, dynamic>>.from(rows[0]);
    final contacts = List<Map<String, dynamic>>.from(rows[1]);
    final contact = contacts.isEmpty ? const <String, dynamic>{} : contacts.first;

    return PatientPanel1Data(
      id: patient['id'] as String,
      curp: patient['curp'] as String? ?? '',
      name: patient['nombre'] as String? ?? '',
      surnames: patient['apellidos'] as String? ?? '',
      birthDate: DateTime.tryParse(patient['fecha_nacimiento']?.toString() ?? ''),
      biologicalSex: patient['sexo_biologico'] as String?,
      bloodType: patient['tipo_sangre'] as String?,
      allergies: allergies
          .map((row) => row['sustancia'] as String? ?? '')
          .where((value) => value.trim().isNotEmpty)
          .toList(),
      emergencyName: contact['nombre'] as String? ?? '',
      emergencyRelationship: contact['parentesco'] as String? ?? '',
      emergencyPhone: contact['telefono'] as String? ?? '',
    );
  }

  Future<String> savePanel1({
    required String organizationId,
    String? patientId,
    required String curp,
    required String name,
    required String surnames,
    required DateTime? birthDate,
    required String? biologicalSex,
    required String? bloodType,
    required List<String> allergies,
    required String emergencyName,
    required String emergencyRelationship,
    required String emergencyPhone,
  }) async {
    final result = await _client.rpc(
      'admin_guardar_paciente_panel1',
      params: {
        'p_organizacion_id': organizationId,
        'p_paciente_id': patientId,
        'p_curp': curp.trim().toUpperCase(),
        'p_nombre': name.trim(),
        'p_apellidos': surnames.trim(),
        'p_fecha_nacimiento': birthDate?.toIso8601String().split('T').first,
        'p_sexo_biologico': _nullable(biologicalSex),
        'p_tipo_sangre': _nullable(bloodType),
        'p_alergias': allergies,
        'p_contacto_nombre': _nullable(emergencyName),
        'p_contacto_parentesco': _nullable(emergencyRelationship),
        'p_contacto_telefono': _nullable(emergencyPhone),
      },
    );
    if (result is! String || result.isEmpty) {
      throw Exception('Supabase no devolvió el identificador del paciente.');
    }
    return result;
  }

  static String _patientName(Map<String, dynamic> patient) =>
      '${patient['nombre'] ?? ''} ${patient['apellidos'] ?? ''}'
          .trim()
          .toLowerCase();

  static String? _nullable(String? value) {
    final cleaned = value?.trim();
    return cleaned == null || cleaned.isEmpty ? null : cleaned;
  }
}
