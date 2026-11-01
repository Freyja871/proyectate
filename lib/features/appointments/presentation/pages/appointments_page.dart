import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/criph_theme.dart';
import '../../data/appointment_repository.dart';

class AppointmentsPage extends StatefulWidget {
  const AppointmentsPage({super.key});

  @override
  State<AppointmentsPage> createState() => _AppointmentsPageState();
}

class _AppointmentsPageState extends State<AppointmentsPage> {
  late final AppointmentRepository _repository;
  late final Future<String> _organizationFuture;
  late final Future<List<AppointmentDoctor>> _doctorsFuture;
  Future<List<AppointmentRecord>>? _appointmentsFuture;
  String? _organizationId;
  String? _error;
  String? _doctorFilterId;
  String? _statusFilter;
  DateTime? _dayFilter;

  @override
  void initState() {
    super.initState();
    _repository = AppointmentRepository(Supabase.instance.client);
    _organizationFuture = _repository.currentOrganizationId();
    _doctorsFuture = _organizationFuture.then(
      (organizationId) =>
          _repository.loadDoctors(organizationId: organizationId),
    );
    _load();
  }

  void _load() {
    _appointmentsFuture = _organizationFuture.then((organizationId) {
      _organizationId = organizationId;
      return _repository.loadAppointments(organizationId: organizationId);
    });
  }

  Future<void> _refresh() async {
    setState(() {
      _error = null;
      _load();
    });
    try {
      await _appointmentsFuture;
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    }
  }

  Future<void> _createAppointment() async {
    String organizationId;
    try {
      organizationId = _organizationId ?? await _organizationFuture;
      if (_organizationId == null && mounted) {
        setState(() => _organizationId = organizationId);
      }
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
      return;
    }
    late final List<AppointmentDoctor> doctors;
    try {
      doctors = await _doctorsFuture;
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
      return;
    }
    final draft = await _showAppointmentDialog(organizationId, doctors);
    if (draft == null) return;

    try {
      await _repository.createAppointment(
        organizationId: organizationId,
        patientId: draft.patientId,
        doctorId: draft.doctorId,
        scheduledAt: draft.scheduledAt,
        reason: draft.reason,
      );
      await _refresh();
      if (mounted) _message('Cita guardada en la agenda.');
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
    }
  }

  Future<_AppointmentDraft?> _showAppointmentDialog(
    String organizationId,
    List<AppointmentDoctor> doctors, {
    AppointmentRecord? appointment,
  }) {
    return showDialog<_AppointmentDraft>(
      context: context,
      builder: (_) => _AppointmentFormDialog(
        organizationId: organizationId,
        repository: _repository,
        doctors: doctors,
        appointment: appointment,
        onValidationMessage: _message,
      ),
    );
  }

  Future<void> _editAppointment(AppointmentRecord appointment) async {
    late final String organizationId;
    late final List<AppointmentDoctor> doctors;
    try {
      organizationId = _organizationId ?? await _organizationFuture;
      doctors = await _doctorsFuture;
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
      return;
    }
    if (!mounted) return;
    final draft = await _showAppointmentDialog(
      organizationId,
      doctors,
      appointment: appointment,
    );
    if (draft == null) return;

    try {
      await _repository.updateAppointment(
        appointmentId: appointment.id,
        status: appointment.status,
        followUp: appointment.followUp,
        patientId: draft.patientId,
        doctorId: draft.doctorId,
        scheduledAt: draft.scheduledAt,
        reason: draft.reason,
      );
      await _refresh();
      if (mounted) _message('Cita actualizada.');
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
    }
  }

  Future<void> _changeStatus(
    AppointmentRecord appointment,
    String status,
  ) async {
    try {
      await _repository.updateAppointment(
        appointmentId: appointment.id,
        status: status,
        followUp: appointment.followUp,
      );
      await _refresh();
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
    }
  }

  Future<void> _editFollowUp(AppointmentRecord appointment) async {
    final controller = TextEditingController(text: appointment.followUp);
    final note = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nota de seguimiento'),
        content: SizedBox(
          width: 500,
          child: TextField(
            controller: controller,
            maxLength: 3000,
            minLines: 3,
            maxLines: 8,
            decoration: const InputDecoration(
              hintText: 'Acuerdos, indicaciones de seguimiento o resultado...',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Guardar seguimiento'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note == null) return;
    try {
      await _repository.updateAppointment(
        appointmentId: appointment.id,
        status: appointment.status,
        followUp: note,
      );
      await _refresh();
    } catch (error) {
      if (mounted) _message(_friendlyError(error));
    }
  }

  String _friendlyError(Object error) {
    final message = error.toString().replaceFirst('Exception: ', '');
    if (message.contains('23505') ||
        message.contains('agenda_citas_medico_horario_uniq')) {
      return 'Ese médico ya tiene una cita programada en ese horario. Elige otra hora.';
    }
    if (message.contains('42703') || message.contains('medico_id')) {
      return 'Actualiza la base de datos con la migración '
          '202610140005_appointment_management.sql.';
    }
    if (message.contains('42P01') ||
        message.contains('relation "agenda_citas" does not exist')) {
      return 'Falta crear la tabla de agenda en Supabase. Aplica la migración 202610140004_appointment_agenda.sql.';
    }
    if (message.contains('Failed host lookup') ||
        message.contains('SocketException')) {
      return 'No hay conexión con Supabase. Revisa internet e inténtalo de nuevo.';
    }
    return 'No se pudo completar la operación: $message';
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Agenda de citas y seguimiento')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createAppointment,
        icon: const Icon(Icons.add),
        label: const Text('Registrar cita'),
      ),
      body: FutureBuilder<List<AppointmentRecord>>(
        future: _appointmentsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || _error != null) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.event_busy_outlined, size: 44),
                      const SizedBox(height: 12),
                      Text(
                        _error ?? _friendlyError(snapshot.error!),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _refresh,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Reintentar'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
          final appointments = snapshot.data ?? const <AppointmentRecord>[];
          if (appointments.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.event_note_outlined,
                      size: 54,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Todavía no hay citas registradas',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Registra una cita para organizar la atención y guardar su seguimiento.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: _createAppointment,
                      icon: const Icon(Icons.add),
                      label: const Text('Registrar primera cita'),
                    ),
                  ],
                ),
              ),
            );
          }
          final filteredAppointments = _filterAppointments(appointments);
          return RefreshIndicator(
            onRefresh: _refresh,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 96),
                  children: [
                    Text(
                      'Citas · ${filteredAppointments.length} '
                      'de ${appointments.length}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    FutureBuilder<List<AppointmentDoctor>>(
                      future: _doctorsFuture,
                      builder: (context, doctorsSnapshot) => _filterControls(
                        doctorsSnapshot.data ?? const <AppointmentDoctor>[],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (filteredAppointments.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 44),
                        child: Column(
                          children: [
                            const Icon(Icons.filter_alt_off_outlined, size: 42),
                            const SizedBox(height: 8),
                            const Text('No hay citas con esos filtros.'),
                            TextButton(
                              onPressed: _clearFilters,
                              child: const Text('Quitar filtros'),
                            ),
                          ],
                        ),
                      )
                    else
                      ...filteredAppointments.map(_appointmentCard),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  List<AppointmentRecord> _filterAppointments(
    List<AppointmentRecord> appointments,
  ) => appointments.where((appointment) {
    if (_doctorFilterId != null && appointment.doctorId != _doctorFilterId) {
      return false;
    }
    if (_statusFilter != null && appointment.status != _statusFilter) {
      return false;
    }
    if (_dayFilter != null) {
      final day = _dayFilter!;
      final scheduled = appointment.scheduledAt.toLocal();
      if (scheduled.year != day.year ||
          scheduled.month != day.month ||
          scheduled.day != day.day) {
        return false;
      }
    }
    return true;
  }).toList();

  Widget _filterControls(List<AppointmentDoctor> doctors) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 220,
          child: DropdownButtonFormField<String>(
            initialValue: _doctorFilterId ?? '',
            decoration: const InputDecoration(
              labelText: 'Médico',
              prefixIcon: Icon(Icons.medical_services_outlined),
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              const DropdownMenuItem(
                value: '',
                child: Text('Todos los médicos'),
              ),
              ...doctors.map(
                (doctor) => DropdownMenuItem(
                  value: doctor.id,
                  child: Text(doctor.name, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
            onChanged: (value) => setState(
              () => _doctorFilterId = value == null || value.isEmpty
                  ? null
                  : value,
            ),
          ),
        ),
        SizedBox(
          width: 240,
          child: DropdownButtonFormField<String>(
            initialValue: _statusFilter ?? '',
            decoration: const InputDecoration(
              labelText: 'Estado',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              const DropdownMenuItem(
                value: '',
                child: Text('Todos los estados'),
              ),
              ..._statuses.map(
                (status) => DropdownMenuItem(
                  value: status,
                  child: _AppointmentStatusBadge(status: status),
                ),
              ),
            ],
            onChanged: (value) => setState(
              () =>
                  _statusFilter = value == null || value.isEmpty ? null : value,
            ),
          ),
        ),
        OutlinedButton.icon(
          onPressed: _selectFilterDay,
          icon: const Icon(Icons.calendar_month_outlined),
          label: Text(
            _dayFilter == null
                ? 'Cualquier día'
                : 'Día: ${_formatDate(_dayFilter!)}',
          ),
        ),
        if (_doctorFilterId != null ||
            _statusFilter != null ||
            _dayFilter != null)
          TextButton.icon(
            onPressed: _clearFilters,
            icon: const Icon(Icons.close),
            label: Text(
              'Limpiar',
              style: TextStyle(color: theme.colorScheme.primary),
            ),
          ),
      ],
    );
  }

  Future<void> _selectFilterDay() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _dayFilter ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (!mounted || date == null) return;
    setState(() => _dayFilter = DateTime(date.year, date.month, date.day));
  }

  void _clearFilters() => setState(() {
    _doctorFilterId = null;
    _statusFilter = null;
    _dayFilter = null;
  });

  Widget _appointmentCard(AppointmentRecord appointment) {
    final theme = Theme.of(context);
    final statusColor = CriphTheme.appointmentStatusColor(
      appointment.status,
      colorBlindMode: CriphThemeController.instance.colorBlindMode,
      brightness: theme.brightness,
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: statusColor.withValues(
                    alpha: theme.brightness == Brightness.dark ? 0.2 : 0.12,
                  ),
                  child: Icon(
                    Icons.event_available_outlined,
                    color: statusColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appointment.patientName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(_formatDateTime(appointment.scheduledAt)),
                      Text(
                        'Médico: ${appointment.doctorName}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                DropdownButton<String>(
                  value: appointment.status,
                  underline: const SizedBox.shrink(),
                  borderRadius: BorderRadius.circular(14),
                  onChanged: (status) {
                    if (status != null && status != appointment.status) {
                      _changeStatus(appointment, status);
                    }
                  },
                  items: _statuses
                      .map(
                        (status) => DropdownMenuItem(
                          value: status,
                          child: _AppointmentStatusBadge(status: status),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Motivo: ${appointment.reason}'),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _editFollowUp(appointment),
              icon: const Icon(Icons.note_alt_outlined),
              label: Text(
                appointment.followUp.isEmpty
                    ? 'Agregar seguimiento'
                    : 'Editar seguimiento',
              ),
            ),
            if (appointment.followUp.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(appointment.followUp, style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _editAppointment(appointment),
                icon: const Icon(Icons.edit_calendar_outlined),
                label: const Text('Editar / reprogramar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppointmentFormDialog extends StatefulWidget {
  final String organizationId;
  final AppointmentRepository repository;
  final List<AppointmentDoctor> doctors;
  final AppointmentRecord? appointment;
  final ValueChanged<String> onValidationMessage;

  const _AppointmentFormDialog({
    required this.organizationId,
    required this.repository,
    required this.doctors,
    this.appointment,
    required this.onValidationMessage,
  });

  @override
  State<_AppointmentFormDialog> createState() => _AppointmentFormDialogState();
}

class _AppointmentFormDialogState extends State<_AppointmentFormDialog> {
  final _searchController = TextEditingController();
  final _reasonController = TextEditingController();
  Map<String, dynamic>? _selectedPatient;
  List<Map<String, dynamic>> _matches = [];
  late DateTime _scheduledAt;
  String? _selectedDoctorId;
  bool _searching = false;
  bool _saving = false;
  int _searchGeneration = 0;
  bool _invalidSearch = false;

  @override
  void initState() {
    super.initState();
    final appointment = widget.appointment;
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    _scheduledAt =
        appointment?.scheduledAt ??
        DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 9);
    final initialDoctorId = appointment?.doctorId;
    _selectedDoctorId =
        widget.doctors.any((doctor) => doctor.id == initialDoctorId)
        ? initialDoctorId
        : (widget.doctors.isEmpty ? null : widget.doctors.first.id);
    if (appointment != null) {
      _selectedPatient = {
        'id': appointment.patientId,
        'nombre': appointment.patientName,
        'apellidos': '',
      };
      _searchController.text = appointment.patientName;
      _reasonController.text = appointment.reason;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _searchPatients(String value) async {
    final generation = ++_searchGeneration;
    if (!RegExp(r'^[A-Za-z0-9ÁÉÍÓÚÜÑáéíóúüñ\s]*$').hasMatch(value)) {
      final shouldShowMessage = !_invalidSearch;
      setState(() {
        _selectedPatient = null;
        _matches = [];
        _searching = false;
        _invalidSearch = true;
      });
      if (shouldShowMessage) {
        widget.onValidationMessage(
          'Favor de ingresar nombres o CURPs válidos, por favor.',
        );
      }
      return;
    }

    _invalidSearch = false;
    setState(() {
      _selectedPatient = null;
      _matches = [];
      _searching = value.trim().length >= 2;
    });
    if (value.trim().length < 2) return;

    try {
      final patients = await widget.repository.searchPatients(
        organizationId: widget.organizationId,
        query: value,
      );
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _matches = patients;
        _searching = false;
      });
    } catch (_) {
      if (!mounted || generation != _searchGeneration) return;
      setState(() => _searching = false);
    }
  }

  Future<void> _selectDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _scheduledAt.isBefore(DateTime.now())
          ? DateTime.now()
          : _scheduledAt,
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledAt),
    );
    if (time == null || !mounted) return;

    setState(() {
      _scheduledAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _save() async {
    final patient = _selectedPatient;
    final reason = _reasonController.text.trim();
    if (patient == null || reason.isEmpty) {
      widget.onValidationMessage('Selecciona un paciente e indica el motivo.');
      return;
    }
    final doctorId = _selectedDoctorId;
    if (doctorId == null) {
      widget.onValidationMessage(
        'No hay médicos activos para asignar la cita.',
      );
      return;
    }
    final appointmentTimeIsUnchanged =
        widget.appointment?.scheduledAt == _scheduledAt;
    if (_scheduledAt.isBefore(DateTime.now()) && !appointmentTimeIsUnchanged) {
      widget.onValidationMessage(
        'La cita debe programarse para una fecha futura.',
      );
      return;
    }

    final appointmentIsActive =
        widget.appointment == null ||
        const ['programada', 'confirmada'].contains(widget.appointment!.status);
    if (appointmentIsActive) {
      setState(() => _saving = true);
      try {
        final conflict = await widget.repository.hasScheduleConflict(
          organizationId: widget.organizationId,
          doctorId: doctorId,
          scheduledAt: _scheduledAt,
          excludingAppointmentId: widget.appointment?.id,
        );
        if (!mounted) return;
        if (conflict) {
          setState(() => _saving = false);
          widget.onValidationMessage(
            'Ese médico ya tiene una cita a esa hora. Elige otro horario.',
          );
          return;
        }
      } catch (_) {
        if (!mounted) return;
        setState(() => _saving = false);
        widget.onValidationMessage(
          'No se pudo comprobar el horario. Revisa la conexión y la migración de agenda.',
        );
        return;
      }
    }

    // Invalidate any pending search before the route starts closing.
    _searchGeneration++;
    Navigator.of(context).pop(
      _AppointmentDraft(
        patientId: patient['id'] as String,
        doctorId: doctorId,
        scheduledAt: _scheduledAt,
        reason: reason,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.appointment == null ? 'Registrar cita' : 'Editar cita',
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _searchController,
                enabled: !_saving,
                decoration: InputDecoration(
                  labelText: 'Buscar paciente por CURP o nombre',
                  prefixIcon: const Icon(Icons.search),
                  errorText: _invalidSearch
                      ? 'Favor de ingresar nombres o CURPs válidos, por favor.'
                      : null,
                  suffixIcon: _searching
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : null,
                ),
                onChanged: _searchPatients,
              ),
              if (_selectedPatient != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Chip(
                    avatar: const Icon(Icons.person, size: 18),
                    label: Text(_patientName(_selectedPatient!)),
                    onDeleted: () => setState(() => _selectedPatient = null),
                  ),
                )
              else if (_matches.isNotEmpty)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 180),
                  child: Card(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _matches.length,
                      itemBuilder: (context, index) {
                        final patient = _matches[index];
                        return ListTile(
                          dense: true,
                          title: Text(_patientName(patient)),
                          subtitle: Text('CURP: ${patient['curp'] ?? '—'}'),
                          onTap: () {
                            ++_searchGeneration;
                            setState(() {
                              _selectedPatient = patient;
                              _matches = [];
                              _searching = false;
                              _searchController.text = _patientName(patient);
                            });
                          },
                        );
                      },
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _selectedDoctorId,
                decoration: const InputDecoration(
                  labelText: 'Médico asignado',
                  prefixIcon: Icon(Icons.medical_services_outlined),
                  border: OutlineInputBorder(),
                ),
                items: widget.doctors
                    .map(
                      (doctor) => DropdownMenuItem(
                        value: doctor.id,
                        child: Text(doctor.name),
                      ),
                    )
                    .toList(),
                onChanged: _saving
                    ? null
                    : (doctorId) =>
                          setState(() => _selectedDoctorId = doctorId),
                hint: const Text('No hay médicos activos'),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _reasonController,
                enabled: !_saving,
                maxLength: 500,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Motivo de la cita',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _saving ? null : _selectDateTime,
                icon: const Icon(Icons.calendar_month_outlined),
                label: Text('Fecha y hora: ${_formatDateTime(_scheduledAt)}'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: _saving
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_outlined),
          label: Text(
            widget.appointment == null ? 'Guardar cita' : 'Guardar cambios',
          ),
        ),
      ],
    );
  }
}

class _AppointmentDraft {
  final String patientId;
  final String doctorId;
  final DateTime scheduledAt;
  final String reason;

  const _AppointmentDraft({
    required this.patientId,
    required this.doctorId,
    required this.scheduledAt,
    required this.reason,
  });
}

String _formatDate(DateTime value) {
  final day = value.day.toString().padLeft(2, '0');
  final month = value.month.toString().padLeft(2, '0');
  return '$day/$month/${value.year}';
}

class _AppointmentStatusBadge extends StatelessWidget {
  final String status;

  const _AppointmentStatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final colorBlindMode = CriphThemeController.instance.colorBlindMode;
    final brightness = Theme.of(context).brightness;
    final color = CriphTheme.appointmentStatusColor(
      status,
      colorBlindMode: colorBlindMode,
      brightness: brightness,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: brightness == Brightness.dark ? 0.2 : 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            _statusLabel(status),
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

const _statuses = [
  'programada',
  'confirmada',
  'atendida',
  'cancelada',
  'no_asistio',
];

String _statusLabel(String status) => switch (status) {
  'programada' => 'Programada',
  'confirmada' => 'Confirmada',
  'atendida' => 'Atendida',
  'cancelada' => 'Cancelada',
  'no_asistio' => 'No asistió',
  _ => status,
};

String _patientName(Map<String, dynamic> patient) =>
    '${patient['nombre'] ?? ''} ${patient['apellidos'] ?? ''}'.trim();

String _formatDateTime(DateTime value) {
  final date = value.toLocal();
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '$day/$month/${date.year} · $hour:$minute';
}
