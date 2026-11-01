import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/patient_repository.dart';
import '../../data/personal_workspace_storage.dart';
import 'medical_record_page.dart';

class PatientSearchPage extends StatefulWidget {
  final bool isNurse;

  const PatientSearchPage({super.key, this.isNurse = false});

  @override
  State<PatientSearchPage> createState() => _PatientSearchPageState();
}

class _PatientSearchPageState extends State<PatientSearchPage> {
  final _searchController = TextEditingController();
  late final PatientRepository _repository;
  late final Future<String> _organizationId;

  List<Map<String, dynamic>> _patients = [];
  bool _searching = false;
  bool _hasSearched = false;
  String? _errorMessage;
  String? _openingPatientId;

  @override
  void initState() {
    super.initState();
    _repository = PatientRepository(Supabase.instance.client);
    _organizationId = _repository.getCurrentOrganizationId();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _searchController.text.trim();
    if (query.length < 2) {
      setState(() {
        _patients = [];
        _errorMessage = 'Escribe al menos 2 caracteres para buscar.';
      });
      return;
    }

    setState(() {
      _searching = true;
      _errorMessage = null;
      _patients = [];
    });

    try {
      final organizationId = await _organizationId;
      final patients = await _repository.searchPatients(
        organizationId: organizationId,
        query: query,
      );
      if (!mounted) return;
      setState(() {
        _patients = patients;
        _hasSearched = true;
      });
    } on PostgrestException catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = _friendlyDatabaseError(error));
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _openPatient(Map<String, dynamic> patient) async {
    final id = patient['id'] as String;
    setState(() => _openingPatientId = id);
    try {
      final record = await _repository.loadPatientRecord(
        organizationId: await _organizationId,
        patientId: id,
      );
      if (!mounted) return;
      final organizationId = record.organizationId;
      if (widget.isNurse && organizationId != null) {
        await PersonalWorkspaceStorage.rememberPatient(
          id: id,
          organizationId: organizationId,
          name: record.name,
        );
        await Supabase.instance.client.rpc(
          'registrar_acceso_expediente',
          params: {
            'p_organizacion_id': organizationId,
            'p_paciente_id': id,
          },
        );
      }
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MedicalRecordPage(
            record: record,
            isNurse: widget.isNurse,
          ),
        ),
      );
    } on PostgrestException catch (error) {
      if (!mounted) return;
      _showError(_friendlyDatabaseError(error));
    } catch (error) {
      if (!mounted) return;
      _showError(_friendlyError(error));
    } finally {
      if (mounted) setState(() => _openingPatientId = null);
    }
  }

  String _friendlyDatabaseError(PostgrestException error) {
    if (error.code == '42501' || error.code == 'PGRST301') {
      return 'Supabase denegó la lectura. Revisa que la sesión y las políticas RLS del médico estén activas.';
    }
    return 'Error de Supabase: ${error.message}';
  }

  String _friendlyError(Object error) {
    final message = error.toString().replaceFirst('Exception: ', '');
    if (message.contains('Failed host lookup') ||
        message.contains('SocketException')) {
      return 'No hay conexión con Supabase. Revisa internet e inténtalo de nuevo.';
    }
    return message;
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 6)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Buscar paciente')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Busca por CURP, nombre o apellidos.',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _search(),
                      decoration: const InputDecoration(
                        labelText: 'CURP o nombre del paciente',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: _searching ? null : _search,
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
              const SizedBox(height: 20),
              if (_errorMessage != null)
                Card(
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(_errorMessage!),
                  ),
                )
              else if (!_searching && _patients.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text(
                      _hasSearched
                          ? 'No se encontraron pacientes activos con ese nombre o CURP en tu organización.'
                          : 'Escribe una CURP, nombre o apellido para iniciar la búsqueda.',
                    ),
                  ),
                )
              else
                ..._patients.map(_patientTile),
            ],
          ),
        ),
      ),
    );
  }

  Widget _patientTile(Map<String, dynamic> patient) {
    final id = patient['id'] as String;
    final name = '${patient['nombre']} ${patient['apellidos']}'.trim();
    final birthDate = patient['fecha_nacimiento'] as String?;
    final subtitle = [
      'CURP: ${patient['curp']}',
      if (birthDate != null) 'Nacimiento: $birthDate',
      if (patient['tipo_sangre'] != null) 'Sangre: ${patient['tipo_sangre']}',
    ].join(' · ');

    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.person_outline)),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: _openingPatientId == id
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.chevron_right),
        onTap: _openingPatientId == null ? () => _openPatient(patient) : null,
      ),
    );
  }
}
