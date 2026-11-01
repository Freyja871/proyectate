import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../appointments/presentation/pages/appointments_page.dart';
import '../../../../core/widgets/section_heading.dart';
import '../../../consultations/presentation/pages/new_consultation_page.dart';
import '../../../profile/presentation/widgets/medical_drawer.dart';
import '../../../vitals/presentation/pages/nurse_vitals_page.dart';
import '../../../vitals/presentation/widgets/vitals_panel.dart';
import '../../data/patient_repository.dart';
import '../../data/personal_workspace_storage.dart';
import '../../models/patient_record.dart';
import '../services/prescription_file_system.dart' as file_system;
import '../widgets/medical_history_panel.dart';
import '../widgets/patient_identity_panel.dart';
import 'patient_search_page.dart';

class MedicalRecordPage extends StatefulWidget {
  final PatientRecord? record;
  final bool isNurse;

  const MedicalRecordPage({super.key, this.record, this.isNurse = false});

  @override
  State<MedicalRecordPage> createState() => _MedicalRecordPageState();
}

class _MedicalRecordPageState extends State<MedicalRecordPage> {
  List<RecentPatientEntry> _recentPatients = [];
  bool _loadingRecent = true;
  String? _openingRecentId;
  String? _welcomeName;

  PatientRecord? get record => widget.record;
  bool get isNurse => widget.isNurse;

  @override
  void initState() {
    super.initState();
    if (record == null) {
      if (isNurse) {
        _loadRecentPatients();
        _loadWelcomeName();
      }
    }
  }

  Future<void> _loadWelcomeName() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;

    final metadata = user.userMetadata ?? const <String, dynamic>{};
    var name = (metadata['nombre_completo'] ??
                metadata['full_name'] ??
                metadata['name'])
            ?.toString()
            .trim();
    name = name == null || name.isEmpty
        ? user.email?.split('@').first
        : name;

    try {
      final profile = await client
          .from('usuarios')
          .select('nombre_completo')
          .eq('id', user.id)
          .maybeSingle();
      final profileName = (profile?['nombre_completo'] as String?)?.trim();
      if (profileName != null && profileName.isNotEmpty) name = profileName;
    } catch (_) {}

    if (mounted) setState(() => _welcomeName = name);
  }

  Future<void> _loadRecentPatients() async {
    try {
      final patients = await PersonalWorkspaceStorage.loadRecentPatients();
      if (!mounted) return;
      setState(() {
        _recentPatients = patients;
        _loadingRecent = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingRecent = false);
    }
  }

  Future<void> _openSearch(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PatientSearchPage(isNurse: isNurse),
      ),
    );
    if (mounted && record == null) _loadRecentPatients();
  }

  Future<void> _openSearchFromDrawer(BuildContext context) async {
    Navigator.of(context).pop();
    await _openSearch(context);
  }

  Future<void> _openAppointmentsFromDrawer(BuildContext context) async {
    Navigator.of(context).pop();
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const AppointmentsPage()));
  }

  Future<void> _openRecentPatient(RecentPatientEntry patient) async {
    setState(() => _openingRecentId = patient.id);
    try {
      final record = await PatientRepository(
        Supabase.instance.client,
      ).loadPatientRecord(
        organizationId: patient.organizationId,
        patientId: patient.id,
      );
      if (isNurse) {
        await Supabase.instance.client.rpc(
          'registrar_acceso_expediente',
          params: {
            'p_organizacion_id': patient.organizationId,
            'p_paciente_id': patient.id,
          },
        );
      }
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MedicalRecordPage(record: record, isNurse: isNurse),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo abrir el expediente: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _openingRecentId = null);
        _loadRecentPatients();
      }
    }
  }

  Future<void> _addPersonalNotes() async {
    final controller = TextEditingController();
    try {
      controller.text = await PersonalWorkspaceStorage.loadNotes();
      if (!mounted) return;
      final shouldSave = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Notas personales'),
          content: SizedBox(
            width: 520,
            child: TextField(
              controller: controller,
              autofocus: true,
              minLines: 6,
              maxLines: 12,
              maxLength: 10000,
              decoration: const InputDecoration(
                hintText: 'Escribe tus notas...',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () => _downloadPersonalNotes(controller.text),
              icon: const Icon(Icons.download_outlined),
              label: const Text('Descargar'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              icon: const Icon(Icons.save_outlined),
              label: const Text('Guardar'),
            ),
          ],
        ),
      );
      if (shouldSave != true || !mounted) return;
      await PersonalWorkspaceStorage.saveNotes(controller.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notas personales guardadas.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudieron guardar las notas: $error')),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _downloadPersonalNotes(String notes) async {
    try {
      final now = DateTime.now();
      final fileName =
          'notas_personales_${now.year}${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}_'
          '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}.txt';
      String? destination;
      final isWindows =
          !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
      if (isWindows) {
        destination = await file_system.defaultPrescriptionPath(fileName);
      } else {
        final location = await getSaveLocation(
          suggestedName: fileName,
          confirmButtonText: 'Descargar notas',
          acceptedTypeGroups: const [
            XTypeGroup(label: 'Archivo de texto', extensions: ['txt']),
          ],
        );
        destination = location?.path;
      }
      if (destination == null) return;

      await XFile.fromData(
        utf8.encode(notes),
        mimeType: 'text/plain',
        name: fileName,
      ).saveTo(destination);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Notas descargadas en $destination')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudieron descargar las notas: $error')),
      );
    }
  }

  Future<void> _openNewConsultation(BuildContext context) async {
    if (isNurse) return;
    final selectedRecord = record;
    if (selectedRecord == null) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => NewConsultationPage(patient: selectedRecord),
      ),
    );
    if (saved != true || !context.mounted) return;

    try {
      final patientId = selectedRecord.id;
      final organizationId = selectedRecord.organizationId;
      if (patientId == null || organizationId == null) {
        throw Exception(
          'No se pudo identificar el expediente para actualizarlo.',
        );
      }
      final updatedRecord = await PatientRepository(
        Supabase.instance.client,
      ).loadPatientRecord(organizationId: organizationId, patientId: patientId);
      if (!context.mounted) return;
      await Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute<void>(
          builder: (_) =>
              MedicalRecordPage(record: updatedRecord, isNurse: isNurse),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'La consulta se guardó, pero no se pudo actualizar el historial. '
            'Cierra y vuelve a abrir el expediente. $error',
          ),
          duration: const Duration(seconds: 7),
        ),
      );
    }
  }

  Future<void> _registerVitals(BuildContext context) async {
    if (!isNurse) return;
    final selectedRecord = record;
    final patientId = selectedRecord?.id;
    final organizationId = selectedRecord?.organizationId;
    if (selectedRecord == null || patientId == null || organizationId == null) {
      return;
    }

    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => RegisterPatientVitalsPage(
          organizationId: organizationId,
          patient: {
            'id': selectedRecord.id,
            'nombre': selectedRecord.name,
            'curp': selectedRecord.curp,
          },
        ),
      ),
    );
    if (saved != true || !context.mounted) return;

    try {
      final updatedRecord = await PatientRepository(
        Supabase.instance.client,
      ).loadPatientRecord(organizationId: organizationId, patientId: patientId);
      if (!context.mounted) return;
      await Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute<void>(
          builder: (_) =>
              MedicalRecordPage(record: updatedRecord, isNurse: true),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Los signos se guardaron, pero no pude actualizar el expediente. '
            'Vuelve a abrir al paciente. $error',
          ),
          duration: const Duration(seconds: 7),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = Supabase.instance.client.auth.currentUser;
    final selectedRecord = record;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isNurse
              ? 'CRIPH · Expediente (solo lectura)'
              : 'CRIPH · Expediente clínico',
        ),
        actions: [
          if (selectedRecord != null)
            IconButton(
              tooltip: 'Cerrar expediente',
              icon: const Icon(Icons.lock_outline),
              onPressed: () {
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
            ),
        ],
      ),
      drawer: MedicalDrawer(
        isNurse: isNurse,
        email: currentUser?.email ?? '',
        onSearchPatient: () => _openSearchFromDrawer(context),
        onOpenAppointments: () => _openAppointmentsFromDrawer(context),
        onOpenPersonalNotes: _addPersonalNotes,
      ),
      body: SafeArea(
        child: selectedRecord == null
            ? _EmptyRecordState(
                onSearch: () => _openSearch(context),
                onAddNotes: _addPersonalNotes,
              welcomeName: _welcomeName,
                recentPatients: isNurse ? _recentPatients : const [],
                loadingRecent: isNurse && _loadingRecent,
                openingRecentId: _openingRecentId,
                onOpenRecent: _openRecentPatient,
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _DataSourceNotice(),
                        if (isNurse) ...[
                          const SizedBox(height: 12),
                          const _NurseReadOnlyNotice(),
                        ],
                        const SizedBox(height: 16),
                        const SectionHeading(
                          title: 'PANEL 1 · Datos personales',
                        ),
                        PatientIdentityPanel(patient: selectedRecord),
                        const SizedBox(height: 24),
                        const SectionHeading(
                          title: 'PANEL 2 · Historial médico',
                        ),
                        MedicalHistoryPanel(
                          patient: selectedRecord,
                          consultations: selectedRecord.consultations,
                        ),
                        const SizedBox(height: 24),
                        const SectionHeading(
                          title: 'PANEL 4 · Signos vitales',
                          subtitle: 'Registro más reciente del paciente',
                        ),
                        VitalsPanel(vitals: selectedRecord.latestVitals),
                        const SizedBox(height: 16),
                        const SectionHeading(
                          title: 'Historial de signos vitales',
                          subtitle:
                              'Todas las tomas, de la más reciente a la más antigua',
                        ),
                        VitalSignsHistoryPanel(
                          history: selectedRecord.vitalsHistory,
                        ),
                        const SizedBox(height: 88),
                      ],
                    ),
                  ),
                ),
              ),
      ),
      floatingActionButton: selectedRecord == null
          ? null
          : FloatingActionButton.extended(
              onPressed: isNurse
                  ? () => _registerVitals(context)
                  : () => _openNewConsultation(context),
              icon: Icon(
                isNurse ? Icons.monitor_heart_outlined : Icons.post_add,
              ),
              label: Text(
                isNurse
                    ? 'Registrar signos vitales'
                    : 'PANEL 3 · Nueva consulta',
              ),
            ),
    );
  }
}

class _NurseReadOnlyNotice extends StatelessWidget {
  const _NurseReadOnlyNotice();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(10),
      child: const Padding(
        padding: EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(Icons.visibility_outlined),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Enfermería: los paneles 1 y 2 son de solo lectura. '
                'Puedes registrar signos vitales; las consultas son para el médico.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyRecordState extends StatelessWidget {
  final VoidCallback onSearch;
  final VoidCallback onAddNotes;
  final String? welcomeName;
  final List<RecentPatientEntry> recentPatients;
  final bool loadingRecent;
  final String? openingRecentId;
  final ValueChanged<RecentPatientEntry> onOpenRecent;

  const _EmptyRecordState({
    required this.onSearch,
    required this.onAddNotes,
    required this.welcomeName,
    required this.recentPatients,
    required this.loadingRecent,
    required this.openingRecentId,
    required this.onOpenRecent,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (welcomeName != null) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      'Hola, $welcomeName',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                ],
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.folder_open_outlined,
                          size: 52,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'No hay un expediente seleccionado',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Busca un paciente por CURP o nombre para cargar su ficha desde Supabase.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'El historial de pacientes recientes se borra al cerrar sesión.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 20),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          alignment: WrapAlignment.center,
                          children: [
                            FilledButton.icon(
                              onPressed: onSearch,
                              icon: const Icon(Icons.search),
                              label: const Text('Buscar paciente'),
                            ),
                            OutlinedButton.icon(
                              onPressed: onAddNotes,
                              icon: const Icon(Icons.note_add_outlined),
                              label: const Text('Agregar notas'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (loadingRecent || recentPatients.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(
                    'Pacientes visitados recientemente',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (loadingRecent)
                    const Center(child: CircularProgressIndicator())
                  else
                    ...recentPatients.map(
                      (patient) => Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.person_outline),
                          ),
                          title: Text(patient.name),
                          trailing: openingRecentId == patient.id
                              ? const SizedBox.square(
                                  dimension: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.chevron_right),
                          onTap: openingRecentId == null
                              ? () => onOpenRecent(patient)
                              : null,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DataSourceNotice extends StatelessWidget {
  const _DataSourceNotice();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFE8F5E9),
      borderRadius: BorderRadius.circular(10),
      child: const Padding(
        padding: EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(Icons.cloud_done_outlined, color: Color(0xFF25632B)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Expediente cargado desde Supabase. Verifica la identidad del paciente antes de continuar.',
                style: TextStyle(color: Color(0xFF1D4D22)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
