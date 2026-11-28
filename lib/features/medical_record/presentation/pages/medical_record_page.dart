import '../../../../core/widgets/full_width_scroll.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../appointments/presentation/pages/appointments_page.dart';
import '../../../../core/widgets/section_heading.dart';
import '../../../consultations/presentation/pages/new_consultation_page.dart';
import '../../../profile/presentation/widgets/medical_drawer.dart';
import '../../../vitals/presentation/pages/nurse_vitals_page.dart';
import '../../../vitals/presentation/widgets/vitals_panel.dart';
import '../../data/patient_repository.dart';
import '../../models/patient_record.dart';
import '../widgets/medical_history_panel.dart';
import '../widgets/patient_identity_panel.dart';
import 'patient_search_page.dart';
import '../../../admin/presentation/pages/patient_invitation_page.dart';

class MedicalRecordPage extends StatelessWidget {
  final PatientRecord? record;
  final bool isNurse;

  const MedicalRecordPage({super.key, this.record, this.isNurse = false});

  Future<void> _openSearch(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PatientSearchPage(isNurse: isNurse),
      ),
    );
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
      ),
      body: SafeArea(
        child: selectedRecord == null
            ? _EmptyRecordState(onSearch: () => _openSearch(context))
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
                        if (!isNurse &&
                            selectedRecord.id != null &&
                            selectedRecord.organizationId != null)
                          Align(
                            alignment: Alignment.centerRight,
                            child: IconButton(
                              tooltip: 'Acceso del paciente',
                              icon: const Icon(Icons.settings_outlined),
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => PatientInvitationPage(
                                    organizationId:
                                        selectedRecord.organizationId!,
                                    patientId: selectedRecord.id!,
                                    patientName: selectedRecord.name,
                                  ),
                                ),
                              ),
                            ),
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

  const _EmptyRecordState({required this.onSearch});

  @override
  Widget build(BuildContext context) {
    return FullWidthScroll(
      maxWidth: 540,
      centerVertically: true,
      padding: const EdgeInsets.all(24),
      child: Card(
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
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onSearch,
                icon: const Icon(Icons.search),
                label: const Text('Buscar paciente'),
              ),
            ],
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
