import 'dart:math';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../medical_record/data/patient_repository.dart';
import '../../../medical_record/data/personal_workspace_storage.dart';
import '../../../medical_record/models/patient_record.dart';

class NurseVitalsPage extends StatefulWidget {
  final String organizationId;

  const NurseVitalsPage({super.key, required this.organizationId});

  @override
  State<NurseVitalsPage> createState() => _NurseVitalsPageState();
}

class _NurseVitalsPageState extends State<NurseVitalsPage> {
  final _search = TextEditingController();
  late final PatientRepository _repository;
  List<Map<String, dynamic>> _patients = [];
  bool _searching = false;
  bool _hasSearched = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = PatientRepository(Supabase.instance.client);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _findPatients() async {
    final query = _search.text.trim();
    if (query.length < 2) {
      setState(() {
        _error = 'Escribe al menos 2 caracteres para buscar.';
        _patients = [];
      });
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
      _patients = [];
    });
    try {
      final patients = await _repository.searchPatients(
        organizationId: widget.organizationId,
        query: query,
      );
      if (!mounted) return;
      setState(() {
        _patients = patients;
        _hasSearched = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  String _friendlyError(Object error) {
    final text = error.toString();
    if (text.contains('42501') || text.contains('PGRST301')) {
      return 'Supabase denegó el acceso. Revisa la membresía de enfermería y las políticas RLS.';
    }
    return 'No se pudo completar la operación: $text';
  }

  Future<void> _openPatient(Map<String, dynamic> patient) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => RegisterPatientVitalsPage(
          organizationId: widget.organizationId,
          patient: patient,
        ),
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Signos vitales guardados en el expediente.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = Supabase.instance.client.auth.currentUser?.email ?? '';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Enfermería · Signos vitales'),
        actions: [
          IconButton(
            tooltip: 'Cerrar sesión',
            onPressed: () async {
              // Se borra el historial reciente, pero se conservan las notas.
              await PersonalWorkspaceStorage.clearRecentPatients();
              await Supabase.instance.client.auth.signOut();
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.health_and_safety_outlined),
                  title: const Text('Panel de enfermería'),
                  subtitle: Text('Sesión: $email'),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Selecciona al paciente antes de registrar una toma.',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _search,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _findPatients(),
                      decoration: const InputDecoration(
                        labelText: 'CURP o nombre del paciente',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: _searching ? null : _findPatients,
                    icon: _searching
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.search),
                    label: const Text('Buscar'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_error != null)
                Card(
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(_error!),
                  ),
                )
              else if (!_searching && _patients.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(_hasSearched
                        ? 'No se encontraron pacientes activos.'
                        : 'Busca por CURP o nombre para comenzar.'),
                  ),
                )
              else
                ..._patients.map((patient) {
                  final name =
                      '${patient['nombre'] ?? ''} ${patient['apellidos'] ?? ''}'
                          .trim();
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.person_outline),
                      ),
                      title: Text(name),
                      subtitle: Text('CURP: ${patient['curp'] ?? 'Sin dato'}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _openPatient(patient),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}

class RegisterPatientVitalsPage extends StatefulWidget {
  final String organizationId;
  final Map<String, dynamic> patient;

  const RegisterPatientVitalsPage({
    super.key,
    required this.organizationId,
    required this.patient,
  });

  @override
  State<RegisterPatientVitalsPage> createState() =>
      _RegisterPatientVitalsPageState();
}

class _RegisterPatientVitalsPageState extends State<RegisterPatientVitalsPage> {
  final _formKey = GlobalKey<FormState>();
  final _weight = TextEditingController();
  final _height = TextEditingController();
  final _systolic = TextEditingController();
  final _diastolic = TextEditingController();
  final _temperature = TextEditingController();
  final _oxygen = TextEditingController();
  final _repository = PatientRepository(Supabase.instance.client);
  final _operationId = _newUuid();
  bool _saving = false;

  @override
  void dispose() {
    _weight.dispose();
    _height.dispose();
    _systolic.dispose();
    _diastolic.dispose();
    _temperature.dispose();
    _oxygen.dispose();
    super.dispose();
  }

  static String _newUuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }

  String? _validateNumber(
    String? raw, {
    required String label,
    required double min,
    required double max,
    required bool requiredValue,
    bool integerOnly = false,
  }) {
    final value = raw?.trim() ?? '';
    if (value.isEmpty) return requiredValue ? 'Este campo es obligatorio.' : null;
    final number = double.tryParse(value.replaceAll(',', '.'));
    if (number == null) return 'Escribe un valor numérico.';
    if (integerOnly && number != number.roundToDouble()) {
      return 'Usa un número entero.';
    }
    if (number < min || number > max) {
      return 'Usa un valor entre ${min.toInt()} y ${max.toInt()}.';
    }
    return null;
  }

  String? _validatePressure(
    String? raw,
    TextEditingController other, {
    required double min,
    required double max,
  }) {
    final value = raw?.trim() ?? '';
    final otherValue = other.text.trim();
    if (value.isEmpty && otherValue.isEmpty) return null;
    if (value.isEmpty || otherValue.isEmpty) {
      return 'Captura ambas cifras o deja las dos vacías.';
    }
    return _validateNumber(
      value,
      label: 'Presión arterial',
      min: min,
      max: max,
      requiredValue: false,
      integerOnly: true,
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    double decimal(TextEditingController controller) =>
        double.parse(controller.text.trim().replaceAll(',', '.'));
    int? integer(TextEditingController controller) =>
        controller.text.trim().isEmpty ? null : int.parse(controller.text.trim());

    final signs = VitalSigns(
      measuredAt: DateTime.now(),
      weightKg: decimal(_weight),
      heightCm: decimal(_height),
      systolic: integer(_systolic),
      diastolic: integer(_diastolic),
      temperatureC: decimal(_temperature),
      oxygenSaturation: integer(_oxygen),
    );
    try {
      await _repository.saveStandaloneVitalSigns(
        organizationId: widget.organizationId,
        patientId: widget.patient['id'] as String,
        operationId: _operationId,
        vitals: signs,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      final details = error.toString();
      final message = details.contains('42501') || details.contains('PGRST301')
          ? 'Supabase rechazó el registro. Verifica que aplicaste la migración de signos y la política de enfermería.'
          : 'No se pudieron guardar los signos: $details';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 8)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required String suffix,
    required double min,
    required double max,
    required bool requiredValue,
    bool integerOnly = false,
    String? Function(String?)? validator,
  }) {
    return SizedBox(
      width: 250,
      child: TextFormField(
        controller: controller,
        enabled: !_saving,
        keyboardType: TextInputType.numberWithOptions(decimal: !integerOnly),
        decoration: InputDecoration(labelText: label, suffixText: suffix),
        validator: validator ??
            (raw) => _validateNumber(
              raw,
              label: label,
              min: min,
              max: max,
              requiredValue: requiredValue,
              integerOnly: integerOnly,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final patientName =
        '${widget.patient['nombre'] ?? ''} ${widget.patient['apellidos'] ?? ''}'
            .trim();
    return Scaffold(
      appBar: AppBar(title: const Text('Registrar signos vitales')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text(patientName),
                    subtitle: Text('CURP: ${widget.patient['curp'] ?? 'Sin dato'}'),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Peso, estatura y temperatura son obligatorios. '
                  'Presión y saturación son opcionales; para presión captura ambas cifras.',
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    _field(controller: _weight, label: 'Peso', suffix: 'kg', min: 1, max: 500, requiredValue: true),
                    _field(controller: _height, label: 'Estatura', suffix: 'cm', min: 30, max: 250, requiredValue: true),
                    _field(
                      controller: _systolic,
                      label: 'Presión sistólica (opcional)',
                      suffix: 'mmHg', min: 40, max: 300, requiredValue: false,
                      integerOnly: true,
                      validator: (raw) => _validatePressure(
                        raw,
                        _diastolic,
                        min: 40,
                        max: 300,
                      ),
                    ),
                    _field(
                      controller: _diastolic,
                      label: 'Presión diastólica (opcional)',
                      suffix: 'mmHg', min: 20, max: 200, requiredValue: false,
                      integerOnly: true,
                      validator: (raw) => _validatePressure(
                        raw,
                        _systolic,
                        min: 20,
                        max: 200,
                      ),
                    ),
                    _field(controller: _temperature, label: 'Temperatura', suffix: '°C', min: 25, max: 45, requiredValue: true),
                    _field(controller: _oxygen, label: 'Saturación de oxígeno (opcional)', suffix: '%', min: 0, max: 100, requiredValue: false, integerOnly: true),
                  ],
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(_saving ? 'Guardando...' : 'Guardar toma'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
