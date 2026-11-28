import '../../medical_record/models/patient_record.dart';

/// Read-only data returned for the account identified by auth.uid() on the server.
class PatientPortalData {
  final PatientRecord patient;
  final List<PatientAppointment> appointments;
  final List<PatientEmergencyContact> contacts;
  final Map<String, dynamic> clinicSettings;
  final String allergyStatus;

  const PatientPortalData({
    required this.patient,
    required this.appointments,
    required this.contacts,
    this.clinicSettings = const {},
    this.allergyStatus = 'desconocido',
  });

  factory PatientPortalData.fromJson(Map<String, dynamic> json) {
    final identity = _map(json['paciente']);
    if (identity['id'] is! String || identity['organizacion_id'] is! String) {
      throw const FormatException('El expediente recibido no es válido.');
    }
    final contacts = _rows(json['contactos_emergencia'])
        .map(
          (row) => PatientEmergencyContact(
            name: _text(row['nombre'], 'Contacto'),
            relationship: _text(row['parentesco']),
            phone: _text(row['telefono']),
          ),
        )
        .toList(growable: false);
    final vitals = _rows(json['signos_vitales']).map(_vitals).toList()
      ..sort((a, b) => b.measuredAt.compareTo(a.measuredAt));
    final consultations = _rows(json['consultas']).map((row) {
      final note = _map(row['nota_consulta']);
      final signs = _map(row['signos_vitales']);
      final items = _rows(row['recetas'])
          .map(
            (item) => PrescriptionItem(
              medication: _text(item['medicamento'], 'Medicamento'),
              concentration: _optional(item['concentracion']),
              dose: _optional(item['dosis']),
              route: _optional(item['via']),
              frequency: _optional(item['frecuencia']),
              duration: _optional(item['duracion']),
              instructions: _optional(item['indicaciones']),
            ),
          )
          .toList(growable: false);
      final plan = _text(note['plan_tratamiento']);
      final treatment = <String>[
        if (plan.isNotEmpty) plan,
        for (final item in items)
          [
            item.medication,
            item.concentration,
            item.dose,
            item.route,
            item.frequency,
            item.duration,
            item.instructions,
          ].whereType<String>().where((value) => value.isNotEmpty).join(' · '),
      ].join('\n');
      return ConsultationRecord(
        id: _optional(row['id']),
        date: _date(row['iniciada_en']),
        doctorName: _text(row['medico_nombre'], 'Médico'),
        reason: _text(row['motivo_visita'], 'Consulta médica'),
        vitals: signs.isEmpty ? null : _vitals(signs),
        diagnosis: _text(note['diagnostico'], 'Sin diagnóstico registrado'),
        treatment: treatment.isEmpty ? 'Sin tratamiento registrado' : treatment,
        treatmentPlan: plan,
        consultationNote: _text(note['nota'], 'Sin notas registradas'),
        prescriptionIds: _ids(row['receta_ids']),
        prescriptionItems: items,
      );
    }).toList()..sort((a, b) => b.date.compareTo(a.date));
    final patient = PatientRecord(
      id: identity['id'] as String,
      organizationId: identity['organizacion_id'] as String,
      name: [identity['nombre'], identity['apellidos']]
          .map((value) => _text(value))
          .where((value) => value.isNotEmpty)
          .join(' '),
      curp: _text(identity['curp'], 'Sin dato'),
      birthDate: DateTime.tryParse(_text(identity['fecha_nacimiento'])),
      biologicalSex: _optional(identity['sexo_biologico']),
      bloodType: _optional(identity['tipo_sangre']),
      allergies: _rows(json['alergias'])
          .map(
            (row) => [
              _text(row['sustancia'], 'Alergia'),
              if (_optional(row['reaccion']) != null)
                'Reacción: ${row['reaccion']}',
              if (_optional(row['gravedad']) != null)
                'Gravedad: ${row['gravedad']}',
            ].join(' · '),
          )
          .toList(growable: false),
      emergencyContact: contacts.isEmpty ? null : contacts.first.description,
      latestVitals: vitals.isEmpty ? null : vitals.first,
      vitalsHistory: List.unmodifiable(vitals),
      consultations: List.unmodifiable(consultations),
    );
    return PatientPortalData(
      patient: patient,
      clinicSettings: _map(json['atencion']),
      allergyStatus: _text(identity['estado_alergias'], 'desconocido'),
      contacts: List.unmodifiable(contacts),
      appointments: List.unmodifiable(
        _rows(json['citas']).map(
          (row) => PatientAppointment(
            id: _text(row['id']),
            scheduledAt: _date(row['programada_en']),
            doctorName: _text(row['medico_nombre'], 'Médico'),
            reason: _text(row['motivo'], 'Cita médica'),
            status: _text(row['estado'], 'programada'),
            location: _text(row['lugar']),
            modality: _text(row['modalidad']),
            preparation: _text(row['preparacion']),
            link: _text(row['enlace']),
          ),
        ),
      ),
    );
  }

  static VitalSigns _vitals(Map<String, dynamic> row) => VitalSigns(
    measuredAt: _date(row['medidos_en']),
    weightKg: _number(row['peso_kg'])?.toDouble(),
    heightCm: _number(row['estatura_cm'])?.toDouble(),
    systolic: _number(row['presion_sistolica'])?.toInt(),
    diastolic: _number(row['presion_diastolica'])?.toInt(),
    temperatureC: _number(row['temperatura_c'])?.toDouble(),
    oxygenSaturation: _number(row['saturacion_o2'])?.toInt(),
    recordedByName: _text(row['registrado_por_nombre'], 'Personal de salud'),
    consultationId: _optional(row['consulta_id']),
    consultationDoctorName: _optional(row['medico_nombre']),
    prescriptionIds: _ids(row['receta_ids']),
  );

  static num? _number(Object? value) =>
      value is num ? value : num.tryParse(value?.toString() ?? '');
  static DateTime _date(Object? value) {
    final result = DateTime.tryParse(value?.toString() ?? '');
    if (result == null) {
      throw const FormatException('Una fecha recibida no es válida.');
    }
    return result.toLocal();
  }

  static String _text(Object? value, [String fallback = '']) =>
      _optional(value) ?? fallback;
  static String? _optional(Object? value) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? null : text;
  }

  static Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : const {};
  static List<Map<String, dynamic>> _rows(Object? value) => value is List
      ? value
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList()
      : const [];
  static List<String> _ids(Object? value) => value is List
      ? value.whereType<String>().toList(growable: false)
      : const [];
}

class PatientEmergencyContact {
  final String name;
  final String relationship;
  final String phone;

  const PatientEmergencyContact({
    required this.name,
    required this.relationship,
    required this.phone,
  });

  String get description => [
    name,
    relationship,
    phone,
  ].where((value) => value.isNotEmpty).join(' · ');
}

class PatientAppointment {
  final String id;
  final DateTime scheduledAt;
  final String doctorName;
  final String reason;
  final String status;
  final String location, modality, preparation, link;

  const PatientAppointment({
    required this.id,
    required this.scheduledAt,
    required this.doctorName,
    required this.reason,
    required this.status,
    this.location = '',
    this.modality = '',
    this.preparation = '',
    this.link = '',
  });

  bool get upcoming =>
      scheduledAt.isAfter(DateTime.now()) &&
      (status == 'programada' || status == 'confirmada');

  String get statusLabel => switch (status) {
    'programada' => 'Programada',
    'confirmada' => 'Confirmada',
    'atendida' => 'Atendida',
    'cancelada' => 'Cancelada',
    'no_asistio' => 'No asistió',
    _ => status,
  };
}
