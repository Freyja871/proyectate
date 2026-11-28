import '../../../../core/widgets/full_width_scroll.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../audit/presentation/pages/backup_audit_page.dart';
import '../../data/admin_patient_repository.dart';
import '../../../medical_record/models/biological_sex.dart';
import '../widgets/admin_options_menu.dart';
import 'patient_invitation_page.dart';
import 'staff_registration_page.dart';
import '../../data/staff_registration_repository.dart';
import '../widgets/admin_profile_picker.dart';
import 'admin_nfc_replacement_page.dart';
import 'portal_service_settings_page.dart';

import '../widgets/admin_profile_directory.dart';

class PatientManagementPage extends StatefulWidget {
  const PatientManagementPage({super.key});
  @override
  State<PatientManagementPage> createState() => _PatientManagementPageState();
}

class _PatientManagementPageState extends State<PatientManagementPage> {
  final _repository = AdminPatientRepository(Supabase.instance.client);
  final _directoryKey = GlobalKey<AdminProfileDirectoryState>();
  late final Future<String> _organizationFuture;
  @override
  void initState() {
    super.initState();
    _organizationFuture = _repository.getOrganizationId();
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
      if (patientId == null) {
        _directoryKey.currentState?.showRole('paciente');
      } else {
        _directoryKey.currentState?.refresh();
      }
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

  Future<void> _openAddProfile() async {
    final profile = await showDialog<AdminProfile>(
      context: context,
      builder: (_) => const AdminProfilePicker(),
    );
    if (!mounted || profile == null) return;
    if (profile == AdminProfile.patient) {
      await _openForm();
      return;
    }
    try {
      final organization = await _organizationFuture;
      if (!mounted) return;
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => StaffRegistrationPage(
            organizationId: organization,
            role: profile == AdminProfile.doctor
                ? StaffRegistrationRole.doctor
                : StaffRegistrationRole.nursing,
          ),
        ),
      );
      if (saved == true && mounted) {
        _directoryKey.currentState?.showRole(
          profile == AdminProfile.doctor ? 'medico' : 'enfermeria',
        );
      }
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _openBackups() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const BackupAuditPage()));
  }

  Future<void> _openPortalAccess(Map<String, dynamic> patient) async {
    try {
      final organizationId = await _organizationFuture;
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => PatientInvitationPage(
            organizationId: organizationId,
            patientId: patient['id'] as String,
            patientName:
                '${patient['nombre'] ?? ''} ${patient['apellidos'] ?? ''}'
                    .trim(),
          ),
        ),
      );
      if (mounted) _directoryKey.currentState?.refresh();
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _replaceNfc(Map<String, dynamic> patient) async {
    try {
      final organization = await _organizationFuture;
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => AdminNfcReplacementPage(
            organizationId: organization,
            patientId: patient['id'] as String,
            patientName:
                '${patient['nombre'] ?? ''} ${patient['apellidos'] ?? ''}',
          ),
        ),
      );
    } catch (error) {
      if (mounted) _showError(error);
    }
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Administración de usuarios'),
      actions: [
        IconButton(
          tooltip: 'Información para pacientes',
          icon: const Icon(Icons.support_agent_outlined),
          onPressed: () async {
            try {
              final org = await _organizationFuture;
              if (!context.mounted) return;
              await Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) =>
                      PortalServiceSettingsPage(organizationId: org),
                ),
              );
            } catch (error) {
              if (mounted) _showError(error);
            }
          },
        ),
        AdminOptionsMenu(
          current: AdminDestination.patients,
          onSelected: (destination) async {
            if (destination == AdminDestination.backups) {
              await _openBackups();
            } else if (destination == AdminDestination.signOut) {
              await Supabase.instance.client.auth.signOut();
            }
          },
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _openAddProfile,
      icon: const Icon(Icons.person_add_alt_1),
      label: const Text('Agregar'),
    ),
    body: AdminProfileDirectory(
      key: _directoryKey,
      organization: _organizationFuture,
      onEditPatient: (profile) => _openForm(patientId: profile.patientId),
      onPatientAccess: (profile) => _openPortalAccess(profile.asPatient()),
      onReplaceNfc: (profile) => _replaceNfc(profile.asPatient()),
    ),
  );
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
  final _contactEmail = TextEditingController();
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
  BiologicalSex? _biologicalSex;
  String? _bloodType;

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
    _contactEmail.dispose();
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
      _contactEmail.text = data.contactEmail ?? "";
      _name.text = data.name;
      _surnames.text = data.surnames;
      _allergies.text = data.allergies.join('\n');
      _emergencyName.text = data.emergencyName;
      _emergencyRelationship.text = data.emergencyRelationship;
      _emergencyPhone.text = data.emergencyPhone;
      setState(() {
        _birthDate = data.birthDate;
        _biologicalSex = BiologicalSex.fromValue(data.biologicalSex);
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
        biologicalSex: _biologicalSex?.code,
        contactEmail: _contactEmail.text,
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
          : Form(
              key: _formKey,
              child: FullWidthListView(
                maxWidth: 850,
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
                  TextFormField(
                    controller: _contactEmail,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    maxLength: 254,
                    decoration: const InputDecoration(
                      labelText: 'Correo del paciente',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                    validator: (value) =>
                        value == null ||
                            value.trim().isEmpty ||
                            RegExp(
                              r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                            ).hasMatch(value.trim())
                        ? null
                        : 'Escribe un correo válido.',
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<BiologicalSex>(
                    initialValue: _biologicalSex,
                    decoration: const InputDecoration(
                      labelText: 'Sexo biológico',
                    ),
                    items: BiologicalSex.values
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(value.label),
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
                        (value) =>
                            DropdownMenuItem(value: value, child: Text(value)),
                      ),
                    ],
                    onChanged: (value) => setState(() => _bloodType = value),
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
                    decoration: const InputDecoration(labelText: 'Parentesco'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _emergencyPhone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Teléfono'),
                  ),
                  const SizedBox(height: 24),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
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
    );
  }

  String? _required(String? value) => value == null || value.trim().isEmpty
      ? 'Este campo es obligatorio.'
      : null;
}
