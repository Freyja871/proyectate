import 'package:supabase_flutter/supabase_flutter.dart';

import '../../medical_record/data/patient_repository.dart';

class AppointmentRecord {
  final String id;
  final String patientId;
  final String patientName;
  final String doctorId;
  final String doctorName;
  final DateTime scheduledAt;
  final String reason;
  final String status;
  final String followUp;

  const AppointmentRecord({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.doctorId,
    required this.doctorName,
    required this.scheduledAt,
    required this.reason,
    required this.status,
    required this.followUp,
  });
}

class AppointmentDoctor {
  final String id;
  final String name;

  const AppointmentDoctor({required this.id, required this.name});
}

class AppointmentRepository {
  final SupabaseClient _client;

  AppointmentRepository(this._client);

  Future<String> currentOrganizationId() async =>
      PatientRepository(_client).getCurrentOrganizationId();

  Future<List<Map<String, dynamic>>> searchPatients({
    required String organizationId,
    required String query,
  }) => PatientRepository(
    _client,
  ).searchPatients(organizationId: organizationId, query: query);

  Future<List<AppointmentDoctor>> loadDoctors({
    required String organizationId,
  }) async {
    final memberships = await _client
        .from('membresias')
        .select('usuario_id')
        .eq('organizacion_id', organizationId)
        .eq('activa', true)
        .eq('rol', 'medico');
    final doctorIds = List<Map<String, dynamic>>.from(
      memberships,
    ).map((row) => row['usuario_id'] as String).toSet().toList();
    if (doctorIds.isEmpty) return [];

    final rows = await _client.rpc(
      'personal_nombres_por_ids',
      params: {'p_usuario_ids': doctorIds},
    );
    final namesById = {
      for (final row in List<Map<String, dynamic>>.from(rows))
        row['id'] as String: (row['nombre_completo'] as String?)?.trim() ?? '',
    };
    return doctorIds
        .map(
          (id) => AppointmentDoctor(
            id: id,
            name: namesById[id]?.isNotEmpty == true ? namesById[id]! : 'Médico',
          ),
        )
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  Future<List<AppointmentRecord>> loadAppointments({
    required String organizationId,
  }) async {
    final rows = await _client
        .from('agenda_citas')
        .select(
          'id, paciente_id, medico_id, creada_por, programada_en, motivo, estado, seguimiento',
        )
        .eq('organizacion_id', organizationId)
        .order('programada_en', ascending: false)
        .limit(300);
    final appointments = List<Map<String, dynamic>>.from(rows);
    if (appointments.isEmpty) return [];

    final patientIds = appointments
        .map((row) => row['paciente_id'] as String)
        .toSet()
        .toList();
    final doctorIds = appointments
        .map(
          (row) => row['medico_id'] as String? ?? row['creada_por'] as String,
        )
        .toSet()
        .toList();
    final patientRows = await _client
        .from('pacientes')
        .select('id, nombre, apellidos')
        .eq('organizacion_id', organizationId)
        .inFilter('id', patientIds);
    final patientsById = {
      for (final row in List<Map<String, dynamic>>.from(patientRows))
        row['id'] as String: '${row['nombre'] ?? ''} ${row['apellidos'] ?? ''}'
            .trim(),
    };
    final doctorRows = await _client.rpc(
      'personal_nombres_por_ids',
      params: {'p_usuario_ids': doctorIds},
    );
    final doctorsById = {
      for (final row in List<Map<String, dynamic>>.from(doctorRows))
        row['id'] as String: row['nombre_completo'] as String? ?? 'Médico',
    };

    return appointments.map((row) {
      final patientId = row['paciente_id'] as String;
      final doctorId =
          row['medico_id'] as String? ?? row['creada_por'] as String;
      return AppointmentRecord(
        id: row['id'] as String,
        patientId: patientId,
        patientName: patientsById[patientId] ?? 'Paciente',
        doctorId: doctorId,
        doctorName: doctorsById[doctorId] ?? 'Médico',
        scheduledAt: DateTime.parse(row['programada_en'] as String).toLocal(),
        reason: row['motivo'] as String,
        status: row['estado'] as String,
        followUp: row['seguimiento'] as String? ?? '',
      );
    }).toList();
  }

  Future<void> createAppointment({
    required String organizationId,
    required String patientId,
    required String doctorId,
    required DateTime scheduledAt,
    required String reason,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('La sesión ya no está activa.');
    await _client.from('agenda_citas').insert({
      'organizacion_id': organizationId,
      'paciente_id': patientId,
      'medico_id': doctorId,
      'programada_en': scheduledAt.toUtc().toIso8601String(),
      'motivo': reason.trim(),
      'estado': 'programada',
      'creada_por': user.id,
    });
  }

  Future<bool> hasScheduleConflict({
    required String organizationId,
    required String doctorId,
    required DateTime scheduledAt,
    String? excludingAppointmentId,
  }) async {
    var query = _client
        .from('agenda_citas')
        .select('id')
        .eq('organizacion_id', organizationId)
        .eq('medico_id', doctorId)
        .eq('programada_en', scheduledAt.toUtc().toIso8601String())
        .inFilter('estado', ['programada', 'confirmada']);
    if (excludingAppointmentId != null) {
      query = query.neq('id', excludingAppointmentId);
    }
    final rows = await query.limit(1);
    return List<Map<String, dynamic>>.from(rows).isNotEmpty;
  }

  Future<void> updateAppointment({
    required String appointmentId,
    required String status,
    required String followUp,
    String? patientId,
    String? doctorId,
    DateTime? scheduledAt,
    String? reason,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('La sesión ya no está activa.');
    await _client
        .from('agenda_citas')
        .update({
          'estado': status,
          'seguimiento': followUp.trim(),
          'actualizada_por': user.id,
          'paciente_id': ?patientId,
          'medico_id': ?doctorId,
          if (scheduledAt != null)
            'programada_en': scheduledAt.toUtc().toIso8601String(),
          if (reason != null) 'motivo': reason.trim(),
        })
        .eq('id', appointmentId);
  }
}
