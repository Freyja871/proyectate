import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/patient_record.dart';

class ConsultationVitalsSaveException implements Exception {
  final String consultationId;
  final Object cause;

  const ConsultationVitalsSaveException({
    required this.consultationId,
    required this.cause,
  });

  @override
  String toString() => cause.toString();
}

class ConsultationPrescriptionSaveException implements Exception {
  final String consultationId;
  final Object cause;

  const ConsultationPrescriptionSaveException({
    required this.consultationId,
    required this.cause,
  });

  @override
  String toString() => cause.toString();
}

class ConsultationRecoveryStatus {
  final bool exists;
  final bool hasNote;
  final bool hasVitals;
  final String? reason;
  final String? diagnosis;
  final String? treatment;
  final String? note;
  final List<PrescriptionItem> prescriptionItems;

  const ConsultationRecoveryStatus({
    required this.exists,
    required this.hasNote,
    required this.hasVitals,
    this.reason,
    this.diagnosis,
    this.treatment,
    this.note,
    this.prescriptionItems = const [],
  });
}

class PrescriptionItemDraft {
  final String medication;
  final String? concentration;
  final String? dose;
  final String? route;
  final String? frequency;
  final String? duration;
  final String? instructions;

  const PrescriptionItemDraft({
    required this.medication,
    this.concentration,
    this.dose,
    this.route,
    this.frequency,
    this.duration,
    this.instructions,
  });

  Map<String, dynamic> toRow({
    required String organizationId,
    required String prescriptionId,
  }) => {
    'organizacion_id': organizationId,
    'receta_id': prescriptionId,
    'medicamento': medication.trim(),
    if (_clean(concentration) != null) 'concentracion': _clean(concentration),
    if (_clean(dose) != null) 'dosis': _clean(dose),
    if (_clean(route) != null) 'via': _clean(route),
    if (_clean(frequency) != null) 'frecuencia': _clean(frequency),
    if (_clean(duration) != null) 'duracion': _clean(duration),
    if (_clean(instructions) != null) 'indicaciones': _clean(instructions),
  };

  static String? _clean(String? value) {
    final cleaned = value?.trim();
    return cleaned == null || cleaned.isEmpty ? null : cleaned;
  }
}

class PatientRepository {
  final SupabaseClient _client;

  PatientRepository(this._client);

  Future<void> createConsultation({
    required String consultationId,
    required String organizationId,
    required String patientId,
    required String reason,
    required String diagnosis,
    required String treatment,
    required String note,
    VitalSigns? vitals,
    List<PrescriptionItemDraft> prescriptionItems = const [],
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('La sesión ya no está activa.');

    var consultation = await _findConsultation(consultationId);
    if (consultation == null) {
      try {
        consultation = await _client
            .from('consultas_medicas')
            .insert({
              'id': consultationId,
              'organizacion_id': organizationId,
              'paciente_id': patientId,
              'medico_id': user.id,
              'creada_por': user.id,
              'motivo_visita': reason.trim(),
            })
            .select('id, organizacion_id, paciente_id, medico_id, creada_por')
            .single();
      } on PostgrestException catch (error) {
        if (error.code != '23505') rethrow;
        consultation = await _findConsultation(consultationId);
        if (consultation == null) rethrow;
      }
    }

    if (consultation['organizacion_id'] != organizationId ||
        consultation['paciente_id'] != patientId ||
        consultation['medico_id'] != user.id ||
        consultation['creada_por'] != user.id) {
      throw Exception(
        'El intento guardado no coincide con este paciente y médico. '
        'No se creó otra consulta.',
      );
    }

    final existingNote = await _client
        .from('notas_consulta')
        .select('consulta_id')
        .eq('consulta_id', consultationId)
        .limit(1)
        .maybeSingle();
    if (existingNote == null) {
      await _client.from('notas_consulta').insert({
        'organizacion_id': organizationId,
        'consulta_id': consultationId,
        'version': 1,
        'autor_id': user.id,
        'diagnostico': diagnosis.trim(),
        'plan_tratamiento': treatment.trim(),
        'nota': note.trim(),
      });
    }

    try {
      await _savePrescriptionItems(
        organizationId: organizationId,
        consultationId: consultationId,
        doctorId: user.id,
        items: prescriptionItems,
      );
    } catch (error) {
      throw ConsultationPrescriptionSaveException(
        consultationId: consultationId,
        cause: error,
      );
    }

    if (vitals != null) {
      try {
        await saveVitalSigns(
          organizationId: organizationId,
          patientId: patientId,
          consultationId: consultationId,
          vitals: vitals,
        );
      } catch (error) {
        throw ConsultationVitalsSaveException(
          consultationId: consultationId,
          cause: error,
        );
      }
    }
  }

  Future<void> _savePrescriptionItems({
    required String organizationId,
    required String consultationId,
    required String doctorId,
    required List<PrescriptionItemDraft> items,
  }) async {
    if (items.isEmpty) return;

    var prescription = await _client
        .from('recetas')
        .select('id')
        .eq('organizacion_id', organizationId)
        .eq('consulta_id', consultationId)
        .limit(1)
        .maybeSingle();
    if (prescription == null) {
      try {
        prescription = await _client
            .from('recetas')
            .insert({
              'organizacion_id': organizationId,
              'consulta_id': consultationId,
              'medico_id': doctorId,
            })
            .select('id')
            .single();
      } on PostgrestException catch (error) {
        if (error.code != '23505') rethrow;
        prescription = await _client
            .from('recetas')
            .select('id')
            .eq('organizacion_id', organizationId)
            .eq('consulta_id', consultationId)
            .limit(1)
            .maybeSingle();
        if (prescription == null) rethrow;
      }
    }

    final prescriptionId = prescription['id'] as String;
    final existingRows = await _client
        .from('detalles_receta')
        .select(
          'medicamento, concentracion, dosis, via, frecuencia, duracion, indicaciones',
        )
        .eq('organizacion_id', organizationId)
        .eq('receta_id', prescriptionId);
    final unmatchedRows = List<Map<String, dynamic>>.from(existingRows);

    for (final item in items) {
      final row = item.toRow(
        organizationId: organizationId,
        prescriptionId: prescriptionId,
      );
      final desired = {
        for (final key in [
          'medicamento',
          'concentracion',
          'dosis',
          'via',
          'frecuencia',
          'duracion',
          'indicaciones',
        ])
          if (row.containsKey(key)) key: row[key],
      };
      final matchIndex = unmatchedRows.indexWhere(
        (stored) => _prescriptionRowsMatch(stored, desired),
      );
      if (matchIndex >= 0) {
        unmatchedRows.removeAt(matchIndex);
      } else {
        await _client.from('detalles_receta').insert(row);
      }
    }
  }

  bool _prescriptionRowsMatch(
    Map<String, dynamic> stored,
    Map<String, dynamic> desired,
  ) {
    for (final key in [
      'medicamento',
      'concentracion',
      'dosis',
      'via',
      'frecuencia',
      'duracion',
      'indicaciones',
    ]) {
      if ((stored[key] as String?)?.trim() !=
          (desired[key] as String?)?.trim()) {
        return false;
      }
    }
    return true;
  }

  Future<Map<String, dynamic>?> _findConsultation(String consultationId) async {
    final row = await _client
        .from('consultas_medicas')
        .select(
          'id, organizacion_id, paciente_id, medico_id, creada_por, '
          'motivo_visita',
        )
        .eq('id', consultationId)
        .maybeSingle();
    return row;
  }

  Future<ConsultationRecoveryStatus> inspectConsultation({
    required String consultationId,
    required String organizationId,
    required String patientId,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('La sesión ya no está activa.');

    final consultation = await _findConsultation(consultationId);
    if (consultation == null) {
      return const ConsultationRecoveryStatus(
        exists: false,
        hasNote: false,
        hasVitals: false,
      );
    }
    if (consultation['organizacion_id'] != organizationId ||
        consultation['paciente_id'] != patientId ||
        consultation['medico_id'] != user.id ||
        consultation['creada_por'] != user.id) {
      throw Exception(
        'El intento pendiente no coincide con este paciente y médico.',
      );
    }

    final results = await Future.wait([
      _client
          .from('notas_consulta')
          .select('consulta_id, diagnostico, plan_tratamiento, nota')
          .eq('consulta_id', consultationId)
          .order('version', ascending: false)
          .limit(1)
          .maybeSingle(),
      _client
          .from('signos_vitales')
          .select('consulta_id')
          .eq('consulta_id', consultationId)
          .limit(1)
          .maybeSingle(),
    ]);
    final prescriptionItems = <String, List<PrescriptionItem>>{};
    await _loadRecipes(
      organizationId: organizationId,
      consultationIds: [consultationId],
      prescriptionIdsByConsultation: {},
      prescriptionItemsByConsultation: prescriptionItems,
    );
    final savedNote = results[0];
    return ConsultationRecoveryStatus(
      exists: true,
      hasNote: results[0] != null,
      hasVitals: results[1] != null,
      reason: consultation['motivo_visita'] as String?,
      diagnosis: savedNote?['diagnostico'] as String?,
      treatment: savedNote?['plan_tratamiento'] as String?,
      note: savedNote?['nota'] as String?,
      prescriptionItems: prescriptionItems[consultationId] ?? const [],
    );
  }

  Future<void> saveVitalSigns({
    required String organizationId,
    required String patientId,
    required String consultationId,
    required VitalSigns vitals,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('La sesión ya no está activa.');

    final existing = await _client
        .from('signos_vitales')
        .select('paciente_id')
        .eq('consulta_id', consultationId)
        .eq('organizacion_id', organizationId)
        .limit(1)
        .maybeSingle();
    if (existing != null) {
      final existingPatientId = existing['paciente_id'] as String?;
      if (existingPatientId == null) {
        await _client
            .from('signos_vitales')
            .update({'paciente_id': patientId})
            .eq('consulta_id', consultationId)
            .eq('organizacion_id', organizationId)
            .isFilter('paciente_id', null);
      } else if (existingPatientId != patientId) {
        throw Exception(
          'Los signos guardados están ligados a otro paciente; no se modificaron.',
        );
      }
      return;
    }

    await _client.from('signos_vitales').insert({
      'organizacion_id': organizationId,
      'paciente_id': patientId,
      'consulta_id': consultationId,
      'registrado_por': user.id,
      'medidos_en': vitals.measuredAt.toUtc().toIso8601String(),
      if (vitals.weightKg != null) 'peso_kg': vitals.weightKg,
      if (vitals.heightCm != null) 'estatura_cm': vitals.heightCm,
      if (vitals.systolic != null) 'presion_sistolica': vitals.systolic,
      if (vitals.diastolic != null) 'presion_diastolica': vitals.diastolic,
      if (vitals.temperatureC != null) 'temperatura_c': vitals.temperatureC,
      if (vitals.oxygenSaturation != null)
        'saturacion_o2': vitals.oxygenSaturation,
    });
  }

  Future<void> saveStandaloneVitalSigns({
    required String organizationId,
    required String patientId,
    required String operationId,
    required VitalSigns vitals,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('La sesión ya no está activa.');

    final existing = await _client
        .from('signos_vitales')
        .select('registro_operacion_id')
        .eq('registro_operacion_id', operationId)
        .limit(1)
        .maybeSingle();
    if (existing != null) return;

    await _client.from('signos_vitales').insert({
      'organizacion_id': organizationId,
      'paciente_id': patientId,
      'consulta_id': null,
      'registro_operacion_id': operationId,
      'registrado_por': user.id,
      'medidos_en': vitals.measuredAt.toUtc().toIso8601String(),
      if (vitals.weightKg != null) 'peso_kg': vitals.weightKg,
      if (vitals.heightCm != null) 'estatura_cm': vitals.heightCm,
      if (vitals.systolic != null) 'presion_sistolica': vitals.systolic,
      if (vitals.diastolic != null) 'presion_diastolica': vitals.diastolic,
      if (vitals.temperatureC != null) 'temperatura_c': vitals.temperatureC,
      if (vitals.oxygenSaturation != null)
        'saturacion_o2': vitals.oxygenSaturation,
    });
  }

  Future<String> getCurrentOrganizationId() async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('La sesión ya no está activa.');

    final row = await _client
        .from('membresias')
        .select('organizacion_id')
        .eq('usuario_id', user.id)
        .eq('activa', true)
        .limit(1)
        .maybeSingle();

    final organizationId = row?['organizacion_id'] as String?;
    if (organizationId == null) {
      throw Exception('Tu usuario no tiene una membresía activa en CRIPH.');
    }
    return organizationId;
  }

  Future<List<Map<String, dynamic>>> searchPatients({
    required String organizationId,
    required String query,
  }) async {
    final cleaned = query.trim().replaceAll('%', '').replaceAll('_', ' ');
    if (cleaned.length < 2) return [];

    const columns =
        'id, organizacion_id, curp, nombre, apellidos, fecha_nacimiento, '
        'sexo_biologico, tipo_sangre, activo';
    final words = cleaned
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty);
    final futures = <Future<List<Map<String, dynamic>>>>[
      _searchColumn(
        organizationId: organizationId,
        columns: columns,
        field: 'curp',
        pattern: '%${cleaned.toUpperCase()}%',
      ),
    ];

    for (final word in words.take(3)) {
      futures.add(
        _searchColumn(
          organizationId: organizationId,
          columns: columns,
          field: 'nombre',
          pattern: '%$word%',
        ),
      );
      futures.add(
        _searchColumn(
          organizationId: organizationId,
          columns: columns,
          field: 'apellidos',
          pattern: '%$word%',
        ),
      );
    }

    final resultSets = await Future.wait(futures);
    final byId = <String, Map<String, dynamic>>{};
    for (final rows in resultSets) {
      for (final row in rows) {
        byId[row['id'] as String] = row;
      }
    }

    final results = byId.values.toList()
      ..sort((a, b) {
        final aName = '${a['nombre']} ${a['apellidos']}'.toLowerCase();
        final bName = '${b['nombre']} ${b['apellidos']}'.toLowerCase();
        return aName.compareTo(bName);
      });
    return results;
  }

  Future<List<Map<String, dynamic>>> _searchColumn({
    required String organizationId,
    required String columns,
    required String field,
    required String pattern,
  }) async {
    final rows = await _client
        .from('pacientes')
        .select(columns)
        .eq('organizacion_id', organizationId)
        .eq('activo', true)
        .ilike(field, pattern)
        .limit(20);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<PatientRecord> loadPatientRecord({
    required String organizationId,
    required String patientId,
  }) async {
    final patient = await _client
        .from('pacientes')
        .select(
          'id, organizacion_id, curp, nombre, apellidos, fecha_nacimiento, '
          'sexo_biologico, tipo_sangre',
        )
        .eq('organizacion_id', organizationId)
        .eq('id', patientId)
        .single();

    final responses = await Future.wait([
      _client
          .from('alergias_pacientes')
          .select('sustancia, reaccion, gravedad')
          .eq('organizacion_id', organizationId)
          .eq('paciente_id', patientId)
          .eq('activa', true),
      _client
          .from('contactos_emergencia')
          .select('nombre, parentesco, telefono, prioridad')
          .eq('organizacion_id', organizationId)
          .eq('paciente_id', patientId)
          .order('prioridad'),
      _client
          .from('consultas_medicas')
          .select('id, medico_id, motivo_visita, iniciada_en')
          .eq('organizacion_id', organizationId)
          .eq('paciente_id', patientId)
          .order('iniciada_en', ascending: false)
          .limit(100),
    ]);

    final allergyRows = List<Map<String, dynamic>>.from(responses[0]);
    final emergencyRows = List<Map<String, dynamic>>.from(responses[1]);
    final consultationRows = List<Map<String, dynamic>>.from(responses[2]);

    final allergies = allergyRows.map((row) {
      final reaction = (row['reaccion'] as String?)?.trim();
      final severity = (row['gravedad'] as String?)?.trim();
      final details = [
        if (reaction != null && reaction.isNotEmpty) 'reacción: $reaction',
        if (severity != null && severity != 'desconocida')
          'gravedad: $severity',
      ];
      final substance = row['sustancia'] as String? ?? 'Sustancia sin nombre';
      return details.isEmpty ? substance : '$substance (${details.join(', ')})';
    }).toList();

    final emergencyContact = emergencyRows.isEmpty
        ? null
        : emergencyRows
              .map((row) {
                final name = row['nombre'] as String? ?? 'Sin nombre';
                final relation = (row['parentesco'] as String?)?.trim();
                final phone = row['telefono'] as String? ?? '';
                return [
                  name,
                  if (relation != null && relation.isNotEmpty) relation,
                  phone,
                ].join(' · ');
              })
              .join('\n');

    final consultationIds = consultationRows
        .map((row) => row['id'] as String)
        .toList();
    final prescriptionIdsByConsultation = <String, List<String>>{};
    final prescriptionItemsByConsultation = <String, List<PrescriptionItem>>{};
    final recipesByConsultation = await _loadRecipes(
      organizationId: organizationId,
      consultationIds: consultationIds,
      prescriptionIdsByConsultation: prescriptionIdsByConsultation,
      prescriptionItemsByConsultation: prescriptionItemsByConsultation,
    );
    final doctorIds = consultationRows
        .map((row) => row['medico_id'] as String?)
        .whereType<String>()
        .toSet()
        .toList();
    final doctorNames = await _loadRecorderNames(doctorIds);
    final doctorNamesByConsultation = {
      for (final row in consultationRows)
        row['id'] as String: doctorNames[row['medico_id']] ?? 'Personal médico',
    };
    final vitalsByConsultation = <String, VitalSigns>{};
    final vitalsHistory = <VitalSigns>[];
    final latestVitals = await _loadVitals(
      organizationId: organizationId,
      patientId: patientId,
      consultationIds: consultationIds,
      output: vitalsByConsultation,
      history: vitalsHistory,
      doctorNamesByConsultation: doctorNamesByConsultation,
      prescriptionIdsByConsultation: prescriptionIdsByConsultation,
    );
    final notesByConsultation = await _loadNotes(
      organizationId: organizationId,
      consultationIds: consultationIds,
    );
    final consultations = consultationRows.map((row) {
      final id = row['id'] as String;
      final note = notesByConsultation[id];
      final recipeLines = recipesByConsultation[id] ?? const <String>[];
      final plan = (note?['plan_tratamiento'] as String?)?.trim();
      final treatmentSections = <String>[
        if (plan != null && plan.isNotEmpty) 'Plan e indicaciones:\n$plan',
        if (recipeLines.isNotEmpty) 'Medicamentos:\n${recipeLines.join('\n')}',
      ];
      final treatment = treatmentSections.isEmpty
          ? 'Sin plan ni receta registrados.'
          : treatmentSections.join('\n\n');
      final consultationDate = _date(row['iniciada_en']) ?? DateTime.now();

      return ConsultationRecord(
        id: id,
        date: consultationDate,
        doctorName: doctorNamesByConsultation[id] ?? 'Personal médico',
        reason: row['motivo_visita'] as String? ?? 'Consulta',
        vitals: vitalsByConsultation[id],
        diagnosis: (note?['diagnostico'] as String?)?.trim().isNotEmpty == true
            ? (note!['diagnostico'] as String)
            : 'Sin diagnóstico registrado.',
        treatment: treatment,
        treatmentPlan: plan ?? '',
        consultationNote: (note?['nota'] as String?)?.trim().isNotEmpty == true
            ? (note!['nota'] as String)
            : 'Sin notas registradas.',
        prescriptionIds: prescriptionIdsByConsultation[id] ?? const [],
        prescriptionItems: prescriptionItemsByConsultation[id] ?? const [],
      );
    }).toList();

    return PatientRecord(
      id: patient['id'] as String,
      organizationId: patient['organizacion_id'] as String,
      name: '${patient['nombre']} ${patient['apellidos']}'.trim(),
      curp: patient['curp'] as String,
      birthDate: _date(patient['fecha_nacimiento']),
      biologicalSex: patient['sexo_biologico'] as String?,
      bloodType: patient['tipo_sangre'] as String?,
      allergies: allergies,
      emergencyContact: emergencyContact,
      latestVitals: latestVitals,
      vitalsHistory: vitalsHistory,
      consultations: consultations,
    );
  }

  Future<VitalSigns?> _loadVitals({
    required String organizationId,
    required String patientId,
    required List<String> consultationIds,
    required Map<String, VitalSigns> output,
    required List<VitalSigns> history,
    required Map<String, String> doctorNamesByConsultation,
    required Map<String, List<String>> prescriptionIdsByConsultation,
  }) async {
    final rows = await _client
        .from('signos_vitales')
        .select(
          'consulta_id, paciente_id, medidos_en, peso_kg, estatura_cm, presion_sistolica, '
          'presion_diastolica, temperatura_c, saturacion_o2, registrado_por',
        )
        .eq('organizacion_id', organizationId)
        .eq('paciente_id', patientId)
        .order('medidos_en', ascending: false);

    final vitalRows = List<Map<String, dynamic>>.from(rows);
    final recorderIds = vitalRows
        .map((row) => row['registrado_por'] as String?)
        .whereType<String>()
        .toSet()
        .toList();
    final recorderNames = await _loadRecorderNames(recorderIds);

    VitalSigns? latest;
    for (final row in vitalRows) {
      final consultationId = row['consulta_id'] as String?;
      final measuredAt = _date(row['medidos_en']) ?? DateTime.now();
      final signs = VitalSigns(
        measuredAt: measuredAt,
        weightKg: _double(row['peso_kg']),
        heightCm: _double(row['estatura_cm']),
        systolic: _integer(row['presion_sistolica']),
        diastolic: _integer(row['presion_diastolica']),
        temperatureC: _double(row['temperatura_c']),
        oxygenSaturation: _integer(row['saturacion_o2']),
        recordedByName:
            recorderNames[row['registrado_por']] ?? 'Personal de salud',
        consultationId: consultationId,
        consultationDoctorName: consultationId == null
            ? null
            : doctorNamesByConsultation[consultationId],
        prescriptionIds: consultationId == null
            ? const []
            : prescriptionIdsByConsultation[consultationId] ?? const [],
      );
      history.add(signs);
      if (consultationId != null && consultationIds.contains(consultationId)) {
        output.putIfAbsent(consultationId, () => signs);
      }
      if (latest == null || measuredAt.isAfter(latest.measuredAt)) {
        latest = signs;
      }
    }
    return latest;
  }

  Future<Map<String, String>> _loadRecorderNames(List<String> userIds) async {
    if (userIds.isEmpty) return const {};
    final currentUser = _client.auth.currentUser;
    final names = <String, String>{};
    final currentUserId = currentUser?.id;
    final currentUserEmail = currentUser?.email;
    final metadata = currentUser?.userMetadata ?? const <String, dynamic>{};
    final metadataName =
        (metadata['nombre_completo'] ??
                metadata['full_name'] ??
                metadata['name'])
            ?.toString()
            .trim();
    if (currentUserId != null) {
      names[currentUserId] = metadataName?.isNotEmpty == true
          ? metadataName!
          : currentUserEmail ?? 'Personal de salud';
    }
    try {
      final rows = await _client
          .from('usuarios')
          .select('id, nombre_completo')
          .inFilter('id', userIds);
      for (final row in List<Map<String, dynamic>>.from(rows)) {
        final id = row['id'] as String?;
        final name = (row['nombre_completo'] as String?)?.trim();
        if (id != null && name != null && name.isNotEmpty) names[id] = name;
      }
    } catch (_) {}

    final missingIds = userIds.where((id) => !names.containsKey(id)).toList();
    if (missingIds.isEmpty) return names;
    try {
      final rows = await _client.rpc(
        'personal_nombres_por_ids',
        params: {'p_usuario_ids': missingIds},
      );
      for (final row in List<Map<String, dynamic>>.from(rows)) {
        final id = row['id'] as String?;
        final name = (row['nombre_completo'] as String?)?.trim();
        if (id != null && name != null && name.isNotEmpty) names[id] = name;
      }
    } catch (_) {}
    return names;
  }

  Future<Map<String, Map<String, dynamic>>> _loadNotes({
    required String organizationId,
    required List<String> consultationIds,
  }) async {
    if (consultationIds.isEmpty) return {};
    final rows = await _client
        .from('notas_consulta')
        .select('consulta_id, version, diagnostico, nota, plan_tratamiento')
        .eq('organizacion_id', organizationId)
        .inFilter('consulta_id', consultationIds)
        .order('version', ascending: false);

    final result = <String, Map<String, dynamic>>{};
    for (final row in List<Map<String, dynamic>>.from(rows)) {
      result.putIfAbsent(row['consulta_id'] as String, () => row);
    }
    return result;
  }

  Future<Map<String, List<String>>> _loadRecipes({
    required String organizationId,
    required List<String> consultationIds,
    required Map<String, List<String>> prescriptionIdsByConsultation,
    required Map<String, List<PrescriptionItem>>
    prescriptionItemsByConsultation,
  }) async {
    if (consultationIds.isEmpty) return {};
    final recipes = await _client
        .from('recetas')
        .select('id, consulta_id')
        .eq('organizacion_id', organizationId)
        .inFilter('consulta_id', consultationIds);
    final recipeRows = List<Map<String, dynamic>>.from(recipes);
    if (recipeRows.isEmpty) return {};

    for (final row in recipeRows) {
      final consultationId = row['consulta_id'] as String?;
      final prescriptionId = row['id'] as String?;
      if (consultationId == null || prescriptionId == null) continue;
      prescriptionIdsByConsultation
          .putIfAbsent(consultationId, () => [])
          .add(prescriptionId);
    }

    final recipeToConsultation = {
      for (final row in recipeRows)
        row['id'] as String: row['consulta_id'] as String,
    };
    final details = await _client
        .from('detalles_receta')
        .select(
          'receta_id, medicamento, concentracion, dosis, via, frecuencia, '
          'duracion, indicaciones',
        )
        .eq('organizacion_id', organizationId)
        .inFilter('receta_id', recipeToConsultation.keys.toList());

    final result = <String, List<String>>{};
    for (final row in List<Map<String, dynamic>>.from(details)) {
      final consultationId = recipeToConsultation[row['receta_id'] as String];
      if (consultationId == null) continue;
      prescriptionItemsByConsultation
          .putIfAbsent(consultationId, () => [])
          .add(
            PrescriptionItem(
              medication: row['medicamento']?.toString() ?? '',
              concentration: row['concentracion']?.toString(),
              dose: row['dosis']?.toString(),
              route: row['via']?.toString(),
              frequency: row['frecuencia']?.toString(),
              duration: row['duracion']?.toString(),
              instructions: row['indicaciones']?.toString(),
            ),
          );
      final line =
          [
                row['medicamento'],
                row['concentracion'],
                row['dosis'],
                row['via'],
                row['frecuencia'],
                row['duracion'],
                row['indicaciones'],
              ]
              .where(
                (value) => value != null && value.toString().trim().isNotEmpty,
              )
              .join(' · ');
      result.putIfAbsent(consultationId, () => []).add(line);
    }
    return result;
  }

  DateTime? _date(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  double? _double(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  int? _integer(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }
}
