import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/criph_theme.dart';
import '../../../audit/presentation/pages/backup_audit_page.dart';
import '../../../medical_record/data/personal_workspace_storage.dart';
import '../../data/admin_patient_repository.dart';
import '../widgets/admin_options_menu.dart';

class PatientManagementPage extends StatefulWidget {
  const PatientManagementPage({super.key});

  @override
  State<PatientManagementPage> createState() => _PatientManagementPageState();
}

class _PatientManagementPageState extends State<PatientManagementPage> {
  final _searchController = TextEditingController();
  final _repository = AdminPatientRepository(Supabase.instance.client);
  late Future<List<Map<String, dynamic>>> _patientsFuture;
  late Future<String> _organizationFuture;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _organizationFuture = _repository.getOrganizationId();
    _patientsFuture = _loadPatients();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _loadPatients() async =>
      _repository.listPatients(
        organizationId: await _organizationFuture,
        query: _searchController.text,
      );

  Future<void> _search() async {
    setState(() {
      _searching = true;
      _patientsFuture = _loadPatients();
    });
    try {
      await _patientsFuture;
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _openForm({String? patientId}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => PatientPanel1FormPage(
          organizationFuture: _organizationFuture,
          patientId: patientId,
        ),
      ),
    );
    if (saved == true && mounted) {
      setState(() => _patientsFuture = _loadPatients());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            patientId == null
                ? 'Paciente registrado.'
                : 'Datos del paciente actualizados.',
          ),
        ),
      );
    }
  }

  Future<void> _openBackups() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const BackupAuditPage()));
  }

  void _showError(Object error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_friendlyError(error)),
        duration: const Duration(seconds: 7),
      ),
    );
  }

  String _friendlyError(Object error) {
    final text = error.toString();
    if (text.contains('42501') || text.contains('PGRST301')) {
      return 'Supabase denegó el acceso. Aplica 202610140012_admin_patient_panel1_grants.sql y confirma que tu membresía esté activa, tenga rol admin y corresponda a la organización.';
    }
    if (text.contains('23505') || text.toLowerCase().contains('duplicate')) {
      return 'Ya existe un paciente con esa CURP.';
    }
    return 'No se pudo completar la operación: $text';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Administración de pacientes'),
        actions: [
          AdminOptionsMenu(
            current: AdminDestination.patients,
            onSelected: (destination) async {
              if (destination == AdminDestination.backups) {
                await _openBackups();
              } else if (destination == AdminDestination.appearance) {
                await showCriphAppearanceSettings(context);
              } else if (destination == AdminDestination.signOut) {
                // Se borra el historial reciente, pero se conservan las notas.
                await PersonalWorkspaceStorage.clearRecentPatients();
                await Supabase.instance.client.auth.signOut();
              }
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Registrar paciente'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1050),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: const ListTile(
                  leading: Icon(Icons.admin_panel_settings_outlined),
                  title: Text('Datos de identificación del paciente'),
                  subtitle: Text(
                    'Solo administración puede registrar o modificar estos datos. '
                    'Médicos y enfermería los consultan desde el expediente.',
                  ),
                ),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                  labelText: 'Buscar paciente por CURP o nombre',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: 'Buscar',
                    onPressed: _searching ? null : _search,
                    icon: _searching
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.arrow_forward),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: _patientsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError) {
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.error_outline),
                        title: const Text(
                          'No se pudieron cargar los pacientes.',
                        ),
                        subtitle: Text(_friendlyError(snapshot.error!)),
                        trailing: IconButton(
                          onPressed: () =>
                              setState(() => _patientsFuture = _loadPatients()),
                          icon: const Icon(Icons.refresh),
                        ),
                      ),
                    );
                  }
                  final patients = snapshot.data ?? const [];
                  if (patients.isEmpty) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          _searchController.text.trim().length >= 2
                              ? 'No se encontraron pacientes activos.'
                              : 'Todavía no hay pacientes registrados. Usa “Registrar paciente” para dar de alta el primero.',
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: patients.map((patient) {
                      final name =
                          '${patient['nombre'] ?? ''} ${patient['apellidos'] ?? ''}'
                              .trim();
                      final birthDate = patient['fecha_nacimiento']?.toString();
                      return Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.person_outline),
                          ),
                          title: Text(name),
                          subtitle: Text(
                            [
                              'CURP: ${patient['curp'] ?? 'Sin dato'}',
                              if (birthDate != null) 'Nacimiento: $birthDate',
                              if (patient['tipo_sangre'] != null)
                                'Sangre: ${patient['tipo_sangre']}',
                            ].join(' · '),
                          ),
                          trailing: const Icon(Icons.edit_outlined),
                          onTap: () =>
                              _openForm(patientId: patient['id'] as String),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 88),
            ],
          ),
        ),
      ),
    );
  }
}

class PatientPanel1FormPage extends StatefulWidget {
  final Future<String> organizationFuture;
  final String? patientId;

  const PatientPanel1FormPage({
    super.key,
    required this.organizationFuture,
    this.patientId,
  });

  @override
  State<PatientPanel1FormPage> createState() => _PatientPanel1FormPageState();
}

class _PatientPanel1FormPageState extends State<PatientPanel1FormPage> {
  final _formKey = GlobalKey<FormState>();
  final _curp = TextEditingController();
  final _name = TextEditingController();
  final _surnames = TextEditingController();
  final _allergies = TextEditingController();
  final _emergencyName = TextEditingController();
  final _emergencyRelationship = TextEditingController();
  final _emergencyPhone = TextEditingController();
  final _repository = AdminPatientRepository(Supabase.instance.client);
  bool _loading = false;
  bool _saving = false;
  DateTime? _birthDate;
  String? _biologicalSex;
  String? _bloodType;

  static const _sexOptions = [
    'Femenino',
    'Masculino',
    'Intersexual',
    'No especificado',
  ];
  static const _bloodTypeOptions = [
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
    'O+',
    'O-',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.patientId != null) _loadExisting();
  }

  @override
  void dispose() {
    _curp.dispose();
    _name.dispose();
    _surnames.dispose();
    _allergies.dispose();
    _emergencyName.dispose();
    _emergencyRelationship.dispose();
    _emergencyPhone.dispose();
    super.dispose();
  }

  Future<void> _loadExisting() async {
    setState(() => _loading = true);
    try {
      final data = await _repository.loadPanel1(
        organizationId: await widget.organizationFuture,
        patientId: widget.patientId!,
      );
      if (!mounted) return;
      _curp.text = data.curp;
      _name.text = data.name;
      _surnames.text = data.surnames;
      _allergies.text = data.allergies.join('\n');
      _emergencyName.text = data.emergencyName;
      _emergencyRelationship.text = data.emergencyRelationship;
      _emergencyPhone.text = data.emergencyPhone;
      setState(() {
        _birthDate = data.birthDate;
        _biologicalSex = _sexOptions.contains(data.biologicalSex)
            ? data.biologicalSex
            : (data.biologicalSex == null ? null : 'No especificado');
        _bloodType = _bloodTypeOptions.contains(data.bloodType)
            ? data.bloodType
            : null;
      });
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectBirthDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 30, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year, now.month, now.day),
      helpText: 'Fecha de nacimiento',
    );
    if (selected != null) setState(() => _birthDate = selected);
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final hasEmergencyData = [
      _emergencyName.text,
      _emergencyRelationship.text,
      _emergencyPhone.text,
    ].any((value) => value.trim().isNotEmpty);
    if (hasEmergencyData &&
        (_emergencyName.text.trim().isEmpty ||
            _emergencyPhone.text.trim().isEmpty)) {
      _showError(
        'Completa el nombre y el teléfono del contacto de emergencia.',
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await _repository.savePanel1(
        organizationId: await widget.organizationFuture,
        patientId: widget.patientId,
        curp: _curp.text,
        name: _name.text,
        surnames: _surnames.text,
        birthDate: _birthDate,
        biologicalSex: _biologicalSex,
        bloodType: _bloodType,
        allergies: _allergies.text
            .split(RegExp(r'[\n,;]+'))
            .map((value) => value.trim())
            .where((value) => value.isNotEmpty)
            .toSet()
            .toList(),
        emergencyName: _emergencyName.text,
        emergencyRelationship: _emergencyRelationship.text,
        emergencyPhone: _emergencyPhone.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(Object error) {
    final text = error.toString();
    final message =
        text.contains('23505') || text.toLowerCase().contains('duplicate')
        ? 'Ya existe un paciente con esa CURP.'
        : text.contains('42501') || text.contains('PGRST301')
        ? 'Supabase denegó el acceso. Aplica 202610140012_admin_patient_panel1_grants.sql y confirma que tu membresía esté activa, tenga rol admin y corresponda a la organización.'
        : 'No se pudieron guardar los datos: $text';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 7)),
    );
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  @override
  Widget build(BuildContext context) {
    final editing = widget.patientId != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Editar paciente' : 'Registrar paciente'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 850),
                child: Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Text(
                        'Datos personales',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Nombre(s)',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: _required,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _surnames,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Apellidos',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: _required,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _curp,
                        textCapitalization: TextCapitalization.characters,
                        maxLength: 18,
                        decoration: const InputDecoration(
                          labelText: 'CURP',
                          prefixIcon: Icon(Icons.badge_outlined),
                        ),
                        validator: (value) {
                          final normalized = value?.trim() ?? '';
                          if (normalized.length != 18) {
                            return 'La CURP debe tener 18 caracteres.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _selectBirthDate,
                        icon: const Icon(Icons.calendar_month_outlined),
                        label: Text(
                          _birthDate == null
                              ? 'Fecha de nacimiento'
                              : 'Nacimiento: ${_formatDate(_birthDate!)}',
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _biologicalSex,
                        decoration: const InputDecoration(
                          labelText: 'Sexo biológico',
                        ),
                        items: _sexOptions
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ),
                            )
                            .toList(),
                        onChanged: (value) =>
                            setState(() => _biologicalSex = value),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _bloodType,
                        decoration: const InputDecoration(
                          labelText: 'Tipo de sangre',
                        ),
                        items: [
                          const DropdownMenuItem<String>(
                            value: null,
                            child: Text('Sin dato'),
                          ),
                          ..._bloodTypeOptions.map(
                            (value) => DropdownMenuItem(
                              value: value,
                              child: Text(value),
                            ),
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _bloodType = value),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Alergias',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _allergies,
                        minLines: 2,
                        maxLines: 5,
                        decoration: const InputDecoration(
                          labelText: 'Alergias conocidas',
                          hintText: 'Escribe una alergia por línea',
                          prefixIcon: Icon(Icons.warning_amber_outlined),
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Contacto de emergencia',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _emergencyName,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(labelText: 'Nombre'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _emergencyRelationship,
                        decoration: const InputDecoration(
                          labelText: 'Parentesco',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _emergencyPhone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Teléfono',
                        ),
                      ),
                      const SizedBox(height: 24),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          onPressed: _saving ? null : _save,
                          icon: _saving
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.save_outlined),
                          label: Text(
                            _saving
                                ? 'Guardando…'
                                : editing
                                ? 'Guardar cambios'
                                : 'Registrar paciente',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  String? _required(String? value) => value == null || value.trim().isEmpty
      ? 'Este campo es obligatorio.'
      : null;
}
