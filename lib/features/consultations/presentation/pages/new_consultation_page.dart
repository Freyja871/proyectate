import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../medical_record/data/patient_repository.dart';
import '../../../medical_record/models/patient_record.dart';

class NewConsultationPage extends StatefulWidget {
  final PatientRecord patient;

  const NewConsultationPage({super.key, required this.patient});

  @override
  State<NewConsultationPage> createState() => _NewConsultationPageState();
}

class _NewConsultationPageState extends State<NewConsultationPage> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();
  final _diagnosis = TextEditingController();
  final _treatment = TextEditingController();
  final _note = TextEditingController();
  final _weight = TextEditingController();
  final _height = TextEditingController();
  final _systolic = TextEditingController();
  final _diastolic = TextEditingController();
  final _temperature = TextEditingController();
  final _oxygenSaturation = TextEditingController();
  final List<_PrescriptionItemFields> _prescriptionItems = [];
  bool _saving = false;
  bool _restoringPending = true;
  bool _pendingRecordExists = false;
  bool _prescriptionPending = false;
  String? _createdConsultationId;
  String? _pendingSubmissionId;
  String? _recoveryError;

  @override
  void initState() {
    super.initState();
    unawaited(_restorePendingSubmission());
  }

  @override
  void dispose() {
    _reason.dispose();
    _diagnosis.dispose();
    _treatment.dispose();
    _note.dispose();
    _weight.dispose();
    _height.dispose();
    _systolic.dispose();
    _diastolic.dispose();
    _temperature.dispose();
    _oxygenSaturation.dispose();
    for (final item in _prescriptionItems) {
      item.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_restoringPending || _recoveryError != null) return;
    if (!_formKey.currentState!.validate()) return;
    if (_systolic.text.trim().isEmpty != _diastolic.text.trim().isEmpty) {
      _showError('Captura tanto la presión sistólica como la diastólica.');
      return;
    }
    final patientId = widget.patient.id;
    final organizationId = widget.patient.organizationId;
    if (patientId == null || organizationId == null) {
      _showError('No se pudo identificar el paciente o la organización.');
      return;
    }

    final vitals = _readVitals();
    final storageKey = _pendingStorageKey;
    if (storageKey == null) {
      _showError('No se pudo identificar tu sesión para proteger el guardado.');
      return;
    }
    final submissionId =
        _pendingSubmissionId ?? _createdConsultationId ?? _newUuid();
    setState(() => _saving = true);
    try {
      final preferences = await SharedPreferences.getInstance();
      final stored = await preferences.setString(storageKey, submissionId);
      if (!stored) {
        throw Exception(
          'No se pudo guardar localmente el identificador seguro del intento. '
          'No se envió la consulta.',
        );
      }
      _pendingSubmissionId = submissionId;
      final repository = PatientRepository(Supabase.instance.client);

      await repository.createConsultation(
        consultationId: submissionId,
        organizationId: organizationId,
        patientId: patientId,
        reason: _reason.text,
        diagnosis: _diagnosis.text,
        treatment: _treatment.text,
        note: _note.text,
        vitals: vitals,
        prescriptionItems: _prescriptionItems
            .map(
              (item) => PrescriptionItemDraft(
                medication: item.medication.text,
                concentration: item.concentration.text,
                dose: item.dose.text,
                route: item.route.text,
                frequency: item.frequency.text,
                duration: item.duration.text,
                instructions: item.instructions.text,
              ),
            )
            .toList(),
      );
      if (!mounted) return;

      try {
        await preferences.remove(storageKey);
      } catch (_) {}
      Navigator.of(context).pop(true);
    } on ConsultationPrescriptionSaveException catch (error) {
      if (!mounted) return;
      setState(() {
        _createdConsultationId = error.consultationId;
        _pendingRecordExists = true;
        _prescriptionPending = true;
      });
      _showError(
        'La consulta y sus notas ya se guardaron, pero la receta quedó '
        'pendiente. Reintenta el guardado para completar la receta y los '
        'signos vitales en la misma consulta. ${error.cause}',
      );
    } on ConsultationVitalsSaveException catch (error) {
      if (!mounted) return;
      setState(() {
        _createdConsultationId = error.consultationId;
        _pendingRecordExists = true;
        _prescriptionPending = false;
      });
      _showError(
        'La consulta y sus notas ya se guardaron, pero Supabase rechazó los '
        'signos vitales. El reintento conservará esta consulta y no la '
        'duplicará. ${error.cause}',
      );
    } on PostgrestException catch (error) {
      if (!mounted) return;
      final message = error.code == '42501' || error.code == 'PGRST301'
          ? 'Supabase rechazó el guardado por permisos. Revisa las políticas RLS para consultas, notas y signos vitales.'
          : 'Error de Supabase: ${error.message}';
      _showError(message);
    } catch (error) {
      if (!mounted) return;
      _showError(error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? get _pendingStorageKey {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    final patientId = widget.patient.id;
    if (userId == null || patientId == null) return null;
    return 'criph_pending_consultation_v1_${userId}_$patientId';
  }

  String get _saveLabel {
    if (_restoringPending) return 'Comprobando…';
    if (_saving) return 'Guardando…';
    if (_createdConsultationId != null) return 'Reintentar guardado';
    if (_pendingSubmissionId != null) return 'Reintentar guardado';
    return 'Guardar consulta';
  }

  void _retryRecovery() {
    setState(() {
      _recoveryError = null;
      _restoringPending = true;
    });
    unawaited(_restorePendingSubmission());
  }

  Future<void> _restorePendingSubmission() async {
    try {
      final key = _pendingStorageKey;
      if (key == null) {
        throw Exception('No se pudo identificar la sesión o el paciente.');
      }
      final preferences = await SharedPreferences.getInstance();
      final pendingId = preferences.getString(key);
      if (pendingId == null) return;

      final patientId = widget.patient.id;
      final organizationId = widget.patient.organizationId;
      if (patientId == null || organizationId == null) {
        throw Exception(
          'No se pudo identificar el paciente o la organización.',
        );
      }

      final status = await PatientRepository(Supabase.instance.client)
          .inspectConsultation(
            consultationId: pendingId,
            organizationId: organizationId,
            patientId: patientId,
          );

      if (!mounted) return;
      if (status.exists && status.hasNote && status.hasVitals) {
        await preferences.remove(key);
        return;
      }

      _pendingSubmissionId = pendingId;
      _pendingRecordExists = status.exists;
      if (status.exists && _reason.text.isEmpty && status.reason != null) {
        _reason.text = status.reason!;
      }
      if (_diagnosis.text.isEmpty) _diagnosis.text = status.diagnosis ?? '';
      if (_treatment.text.isEmpty) _treatment.text = status.treatment ?? '';
      if (_note.text.isEmpty) _note.text = status.note ?? '';
      if (_prescriptionItems.isEmpty) {
        for (final item in status.prescriptionItems) {
          final fields = _PrescriptionItemFields();
          fields.medication.text = item.medication;
          fields.concentration.text = item.concentration ?? '';
          fields.dose.text = item.dose ?? '';
          fields.route.text = item.route ?? '';
          fields.frequency.text = item.frequency ?? '';
          fields.duration.text = item.duration ?? '';
          fields.instructions.text = item.instructions ?? '';
          _prescriptionItems.add(fields);
        }
      }
      if (status.exists && status.hasNote && !status.hasVitals) {
        _createdConsultationId = pendingId;
        _prescriptionPending = status.prescriptionItems.isEmpty;
      }
    } catch (error) {
      _recoveryError =
          'No pude comprobar si ya existe un intento anterior. Para evitar '
          'duplicados, no guardes otra consulta todavía. ${error.toString()}';
    } finally {
      if (mounted) setState(() => _restoringPending = false);
    }
  }

  String _newUuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 7)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('PANEL 3 · Nueva consulta')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text(
                      'Paciente: ${widget.patient.name}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_restoringPending)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Text('Comprobando si hay un guardado pendiente…'),
                    ),
                  ),
                if (_recoveryError != null)
                  Card(
                    color: Theme.of(context).colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_recoveryError!),
                          TextButton.icon(
                            onPressed: _retryRecovery,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Volver a comprobar'),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_createdConsultationId != null)
                  Card(
                    color: Theme.of(context).colorScheme.errorContainer,
                    child: const Padding(
                      padding: EdgeInsets.all(14),
                      child: Text(
                        'La consulta ya está guardada. Revisa los medicamentos '
                        'y signos vitales pendientes antes de reintentar el '
                        'guardado. Se conservará la misma consulta.',
                      ),
                    ),
                  ),
                if (_pendingRecordExists && _createdConsultationId == null)
                  Card(
                    child: const Padding(
                      padding: EdgeInsets.all(14),
                      child: Text(
                        'Se encontró un intento anterior incompleto. Al guardar '
                        'se reutilizará el mismo identificador y no se creará '
                        'otra consulta.',
                      ),
                    ),
                  ),
                if (_createdConsultationId != null) const SizedBox(height: 12),
                TextFormField(
                  controller: _reason,
                  decoration: const InputDecoration(
                    labelText: 'Motivo de visita',
                  ),
                  validator: _createdConsultationId == null ? _required : null,
                  textCapitalization: TextCapitalization.sentences,
                  enabled: _createdConsultationId == null,
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'SIGNOS VITALES AL INGRESO',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Peso, estatura y temperatura son obligatorios. La presión '
                  'arterial y la saturación son opcionales; para la presión '
                  'captura ambas cifras o deja ambas vacías.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    _vitalField(
                      controller: _weight,
                      label: 'Peso',
                      suffix: 'kg',
                      min: 1,
                      max: 500,
                      enabled: !_saving,
                      isRequired: true,
                    ),
                    _vitalField(
                      controller: _height,
                      label: 'Estatura',
                      suffix: 'cm',
                      min: 30,
                      max: 250,
                      enabled: !_saving,
                      isRequired: true,
                    ),
                    _vitalField(
                      controller: _systolic,
                      label: 'Presión sistólica (opcional)',
                      suffix: 'mmHg',
                      min: 40,
                      max: 300,
                      integerOnly: true,
                      enabled: !_saving,
                    ),
                    _vitalField(
                      controller: _diastolic,
                      label: 'Presión diastólica (opcional)',
                      suffix: 'mmHg',
                      min: 20,
                      max: 200,
                      integerOnly: true,
                      enabled: !_saving,
                    ),
                    _vitalField(
                      controller: _temperature,
                      label: 'Temperatura',
                      suffix: '°C',
                      min: 25,
                      max: 45,
                      enabled: !_saving,
                      isRequired: true,
                    ),
                    _vitalField(
                      controller: _oxygenSaturation,
                      label: 'Saturación de oxígeno (opcional)',
                      suffix: '%',
                      min: 0,
                      max: 100,
                      integerOnly: true,
                      enabled: !_saving,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _diagnosis,
                  decoration: const InputDecoration(labelText: 'Diagnóstico'),
                  validator: _createdConsultationId == null ? _required : null,
                  minLines: 2,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  enabled: _createdConsultationId == null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _treatment,
                  decoration: const InputDecoration(
                    labelText: 'Plan de tratamiento e indicaciones',
                    helperText:
                        'Describe cuidados o indicaciones generales. Captura los medicamentos abajo para generar una receta con ID.',
                  ),
                  minLines: 2,
                  maxLines: 5,
                  validator: _createdConsultationId == null ? _required : null,
                  textCapitalization: TextCapitalization.sentences,
                  enabled: _createdConsultationId == null,
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'RECETA MÉDICA',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Agrega cada medicamento como un detalle. Al guardar, se creará una receta vinculada al ID de esta consulta.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                ..._prescriptionItems.asMap().entries.map((entry) {
                  final index = entry.key;
                  final item = entry.value;
                  return Card(
                    key: ObjectKey(item),
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Medicamento ${index + 1}',
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Quitar medicamento',
                                onPressed: !_canEditPrescription
                                    ? null
                                    : () => setState(() {
                                        _prescriptionItems.removeAt(index);
                                        item.dispose();
                                      }),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                          TextFormField(
                            controller: item.medication,
                            enabled: _canEditPrescription,
                            decoration: const InputDecoration(
                              labelText: 'Medicamento *',
                            ),
                            validator: (value) {
                              if (_prescriptionItems.contains(item) &&
                                  (value == null || value.trim().isEmpty)) {
                                return 'Escribe el nombre del medicamento.';
                              }
                              return null;
                            },
                            textCapitalization: TextCapitalization.sentences,
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            children: [
                              _prescriptionField(
                                item.concentration,
                                'Concentración',
                              ),
                              _prescriptionField(item.dose, 'Dosis'),
                              _prescriptionField(item.route, 'Vía'),
                              _prescriptionField(item.frequency, 'Frecuencia'),
                              _prescriptionField(item.duration, 'Duración'),
                              _prescriptionField(
                                item.instructions,
                                'Indicaciones',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: !_canEditPrescription
                        ? null
                        : () => setState(
                            () => _prescriptionItems.add(
                              _PrescriptionItemFields(),
                            ),
                          ),
                    icon: const Icon(Icons.add),
                    label: const Text('Agregar medicamento'),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _note,
                  decoration: const InputDecoration(
                    labelText: 'Notas de la consulta',
                    helperText:
                        'Estas notas forman parte de la consulta del paciente.',
                  ),
                  minLines: 3,
                  maxLines: 6,
                  validator: _createdConsultationId == null ? _required : null,
                  textCapitalization: TextCapitalization.sentences,
                  enabled: _createdConsultationId == null,
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed:
                      _saving || _restoringPending || _recoveryError != null
                      ? null
                      : _save,
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(_saveLabel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? _required(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Este campo es obligatorio';
    }
    return null;
  }

  Widget _vitalField({
    required TextEditingController controller,
    required String label,
    required String suffix,
    required double min,
    required double max,
    required bool enabled,
    bool isRequired = false,
    bool integerOnly = false,
  }) {
    return SizedBox(
      width: 250,
      child: TextFormField(
        controller: controller,
        enabled: enabled,
        keyboardType: TextInputType.numberWithOptions(decimal: !integerOnly),
        decoration: InputDecoration(labelText: label, suffixText: suffix),
        validator: (raw) {
          final value = raw?.trim() ?? '';
          if (value.isEmpty) {
            return isRequired ? 'Este campo es obligatorio.' : null;
          }
          final parsed = double.tryParse(value.replaceAll(',', '.'));
          if (parsed == null) return 'Escribe un valor numérico.';
          if (integerOnly && parsed != parsed.roundToDouble()) {
            return 'Usa un número entero.';
          }
          if (parsed < min || parsed > max) {
            return 'Usa un valor entre ${min.toInt()} y ${max.toInt()}.';
          }
          return null;
        },
      ),
    );
  }

  bool get _canEditPrescription =>
      !_saving && (_createdConsultationId == null || _prescriptionPending);

  Widget _prescriptionField(TextEditingController controller, String label) =>
      SizedBox(
        width: 245,
        child: TextFormField(
          controller: controller,
          enabled: _canEditPrescription,
          decoration: InputDecoration(labelText: label),
          textCapitalization: TextCapitalization.sentences,
        ),
      );

  VitalSigns? _readVitals() {
    double? decimal(TextEditingController controller) {
      final value = controller.text.trim().replaceAll(',', '.');
      return value.isEmpty ? null : double.tryParse(value);
    }

    int? integer(TextEditingController controller) {
      final value = controller.text.trim();
      return value.isEmpty ? null : int.tryParse(value);
    }

    final weight = decimal(_weight);
    final height = decimal(_height);
    final systolic = integer(_systolic);
    final diastolic = integer(_diastolic);
    final temperature = decimal(_temperature);
    final oxygen = integer(_oxygenSaturation);
    if ([
      weight,
      height,
      systolic,
      diastolic,
      temperature,
      oxygen,
    ].every((value) => value == null)) {
      return null;
    }

    return VitalSigns(
      measuredAt: DateTime.now(),
      weightKg: weight,
      heightCm: height,
      systolic: systolic,
      diastolic: diastolic,
      temperatureC: temperature,
      oxygenSaturation: oxygen,
    );
  }
}

class _PrescriptionItemFields {
  final medication = TextEditingController();
  final concentration = TextEditingController();
  final dose = TextEditingController();
  final route = TextEditingController();
  final frequency = TextEditingController();
  final duration = TextEditingController();
  final instructions = TextEditingController();

  void dispose() {
    medication.dispose();
    concentration.dispose();
    dose.dispose();
    route.dispose();
    frequency.dispose();
    duration.dispose();
    instructions.dispose();
  }
}
