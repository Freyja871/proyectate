import '../../../../core/widgets/full_width_scroll.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../medical_record/presentation/widgets/patient_identity_panel.dart';
import '../../../vitals/presentation/widgets/vitals_panel.dart';
import '../../data/patient_portal_repository.dart';
import '../../models/patient_portal_data.dart';
import '../widgets/patient_appointments_section.dart';
import '../widgets/patient_medical_history_section.dart';
import '../widgets/patient_summary_card.dart';
import '../widgets/patient_daily_overview.dart';
import '../widgets/patient_appointment_card.dart';
import '../widgets/patient_follow_up.dart';
import '../widgets/patient_readable_sections.dart';

class PatientHomePage extends StatefulWidget {
  final String organizationId;
  final SupabaseClient? client;
  final VoidCallback? onNfcSettings, onLock;
  final Future<PatientPortalData> Function()? loadData;
  final Widget? homeNotice;
  final VoidCallback? onChangePassword;
  const PatientHomePage({
    super.key,
    required this.organizationId,
    this.client,
    this.onNfcSettings,
    this.onLock,
    this.loadData,
    this.homeNotice,
    this.onChangePassword,
  });
  @override
  State<PatientHomePage> createState() => _PatientHomePageState();
}

class _PatientHomePageState extends State<PatientHomePage> {
  SupabaseClient get _client => widget.client ?? Supabase.instance.client;
  late Future<PatientPortalData> _data;
  PatientPortalData? _current;
  DateTime? _updatedAt;
  int _panel = 0;
  bool _refreshing = false, _signingOut = false;
  static const _labels = [
    'Inicio',
    'Mis consultas',
    'Mis mediciones',
    'Mis citas',
    'Mis notas y pendientes',
    'Mi perfil',
    'Mis medicamentos',
    'Ayuda y contacto',
  ];
  static const _icons = [
    Icons.home_outlined,
    Icons.medical_information_outlined,
    Icons.monitor_heart_outlined,
    Icons.calendar_month_outlined,
    Icons.checklist_outlined,
    Icons.person_outline,
    Icons.medication_outlined,
    Icons.help_outline,
  ];

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<PatientPortalData> _load() async {
    final result =
        await (widget.loadData?.call() ??
            PatientPortalRepository(
              _client,
            ).loadPatientPortalData(organizationId: widget.organizationId));
    if (mounted) {
      _current = result;
      _updatedAt = DateTime.now();
    }
    return result;
  }

  PatientFollowUpStore? get _store {
    final user = _client.auth.currentUser;
    return user == null
        ? null
        : PatientFollowUpStore(
            '${Uri.parse(SupabaseConfig.url).host}.${user.id}.${widget.organizationId}',
          );
  }

  void _select(int value) => setState(() => _panel = value);
  Future<void> _refresh() async {
    if (_refreshing || _signingOut) return;
    setState(() {
      _refreshing = true;
      _data = _load();
    });
    try {
      await _data;
    } catch (_) {
      /* Presented by FutureBuilder. */
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      await _client.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo cerrar la sesión. Intenta de nuevo.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  Future<void> _more() async {
    final value = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final i in [6, 2, 5, 7])
                ListTile(
                  leading: Icon(_icons[i]),
                  title: Text(_labels[i]),
                  onTap: () => Navigator.pop(context, i),
                ),
            ],
          ),
        ),
      ),
    );
    if (value != null && mounted) _select(value);
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(
      context,
    ).copyWith(cardTheme: Theme.of(context).cardTheme.copyWith(elevation: 0)),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 1000;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              _labels[_panel],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              if (widget.onChangePassword != null)
                PopupMenuButton<String>(
                  tooltip: 'Mi cuenta',
                  onSelected: (_) => widget.onChangePassword!(),
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'password',
                      child: Text('Cambiar contraseña'),
                    ),
                  ],
                ),
              if (widget.onNfcSettings != null)
                IconButton(
                  tooltip: 'Mi tarjeta NFC',
                  onPressed: widget.onNfcSettings,
                  icon: const Icon(Icons.nfc),
                ),
              if (widget.onLock != null)
                IconButton(
                  tooltip: 'Bloquear portal',
                  onPressed: widget.onLock,
                  icon: const Icon(Icons.lock_outline),
                ),
              IconButton(
                tooltip: 'Actualizar información',
                onPressed: _refreshing || _signingOut ? null : _refresh,
                icon: const Icon(Icons.refresh),
              ),
              IconButton(
                tooltip: 'Cerrar sesión',
                onPressed: _signingOut ? null : _signOut,
                icon: const Icon(Icons.logout),
              ),
            ],
          ),
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: switch (_panel) {
                    0 => 0,
                    1 => 1,
                    3 => 2,
                    4 => 3,
                    _ => 4,
                  },
                  labelBehavior:
                      NavigationDestinationLabelBehavior.onlyShowSelected,
                  onDestinationSelected: (i) =>
                      i == 4 ? _more() : _select([0, 1, 3, 4][i]),
                  destinations: [
                    for (final i in [0, 1, 3, 4])
                      NavigationDestination(
                        icon: Icon(_icons[i]),
                        label: i == 4 ? 'Mis notas' : _labels[i],
                      ),
                    const NavigationDestination(
                      icon: Icon(Icons.more_horiz),
                      label: 'Más',
                    ),
                  ],
                ),
          body: Row(
            children: [
              if (wide)
                SizedBox(
                  width: 220,
                  child: Material(
                    color: Theme.of(context).colorScheme.surface,
                    child: ListView(
                      children: [
                        for (final i in [0, 1, 6, 2, 3, 4, 5, 7])
                          ListTile(
                            selected: _panel == i,
                            selectedTileColor: Theme.of(
                              context,
                            ).colorScheme.primaryContainer,
                            leading: Icon(_icons[i]),
                            title: Text(_labels[i]),
                            onTap: () => _select(i),
                          ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: _panel == 4
                    ? (_store == null
                          ? const Center(
                              child: Text(
                                'Tu sesión terminó. Vuelve a entrar.',
                              ),
                            )
                          : PatientFollowUp(
                              key: ValueKey(_store!.scope),
                              store: _store!,
                              appointments: _current?.appointments ?? const [],
                            ))
                    : FutureBuilder<PatientPortalData>(
                        future: _data,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState !=
                              ConnectionState.done) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          if (snapshot.hasError || !snapshot.hasData) {
                            return Center(
                              child: SingleChildScrollView(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (_panel == 0 &&
                                          widget.homeNotice != null)
                                        widget.homeNotice!,
                                      const Icon(
                                        Icons.cloud_off_outlined,
                                        size: 44,
                                      ),
                                      const SizedBox(height: 12),
                                      const Text(
                                        'No se pudo cargar tu información',
                                      ),
                                      Text(
                                        snapshot.error is PatientPortalException
                                            ? (snapshot.error
                                                      as PatientPortalException)
                                                  .message
                                            : 'Revisa tu conexión y vuelve a intentarlo.',
                                        textAlign: TextAlign.center,
                                      ),
                                      FilledButton(
                                        onPressed: _refresh,
                                        child: const Text('Intentar de nuevo'),
                                      ),
                                      TextButton(
                                        onPressed: () => _select(4),
                                        child: const Text(
                                          'Abrir mis notas personales',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }
                          final data = snapshot.requireData;
                          return RefreshIndicator(
                            onRefresh: _refresh,
                            child: FullWidthListView(
                              maxWidth: 880,
                              key: PageStorageKey('patient-panel-$_panel'),
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.all(16),
                              children: [
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 12,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () => _select(5),
                                      icon: const Icon(Icons.person_outline),
                                      label: Text(data.patient.name),
                                    ),
                                    if (_updatedAt != null)
                                      Text(
                                        'Datos del portal consultados: ${patientDate(_updatedAt!, includeTime: true)}',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                if (_panel == 0 && widget.homeNotice != null)
                                  widget.homeNotice!,
                                ..._content(data),
                                const SizedBox(height: 24),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    ),
  );

  List<Widget> _content(PatientPortalData data) => switch (_panel) {
    0 => [
      PatientDailyOverview(data: data, onOpenPanel: _select),
      if (_store != null)
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _store!.load(),
          builder: (context, snapshot) {
            final pending =
                snapshot.data?.where((i) => i['done'] == false).length ?? 0;
            return ListTile(
              leading: const Icon(Icons.checklist_outlined),
              title: Text(
                snapshot.hasError
                    ? 'Revisar mis notas personales'
                    : '$pending pendientes personales',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _select(4),
            );
          },
        ),
      TextButton.icon(
        onPressed: () => _select(7),
        icon: const Icon(Icons.help_outline),
        label: const Text('Ayuda, contacto y cómo agendar'),
      ),
    ],
    1 => [PatientMedicalHistorySection(patient: data.patient)],
    2 => [
      VitalsPanel(vitals: data.patient.latestVitals),
      const SizedBox(height: 16),
      const Text('Historial de mediciones'),
      VitalSignsHistoryPanel(history: data.patient.vitalsHistory),
    ],
    3 => _appointments(data.appointments),
    5 => [
      if (widget.onChangePassword != null)
        OutlinedButton.icon(
          onPressed: widget.onChangePassword,
          icon: const Icon(Icons.password),
          label: const Text('Cambiar contraseña'),
        ),
      if (widget.onNfcSettings != null)
        OutlinedButton.icon(
          onPressed: widget.onNfcSettings,
          icon: const Icon(Icons.nfc),
          label: const Text('Mi tarjeta NFC'),
        ),
      PatientSummaryCard(
        name: data.patient.name,
        email: _client.auth.currentUser?.email,
      ),
      PatientIdentityPanel(
        patient: data.patient,
        allergyStatus: data.allergyStatus,
      ),
      const Text('Para corregir datos, contacta a administración.'),
      TextButton(
        onPressed: () => _select(7),
        child: const Text('Ver ayuda y contacto'),
      ),
      for (final contact in data.contacts)
        ListTile(
          title: Text(contact.name),
          subtitle: SelectableText(contact.description),
          trailing: contact.phone.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Copiar teléfono',
                  icon: const Icon(Icons.copy_outlined),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: contact.phone));
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Teléfono copiado.')),
                      );
                    }
                  },
                ),
        ),
    ],
    6 => [PatientMedications(patient: data.patient)],
    _ => [PatientHelp(settings: data.clinicSettings)],
  };
  List<Widget> _appointments(List<PatientAppointment> records) {
    final upcoming = records.where((a) => a.upcoming).toList()
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    final canceled = records.where((a) => a.status == 'cancelada').toList()
      ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
    final others =
        records.where((a) => !a.upcoming && a.status != 'cancelada').toList()
          ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
    return [
      PatientAppointmentsSection<PatientAppointment>(
        title: 'Próximas citas',
        appointments: upcoming,
        appointmentBuilder: (_, a) => PatientAppointmentCard(appointment: a),
      ),
      if (upcoming.isEmpty)
        TextButton(
          onPressed: () => _select(7),
          child: const Text('Cómo agendar una cita'),
        ),
      if (others.isNotEmpty)
        PatientAppointmentsSection<PatientAppointment>(
          title: 'Anteriores y finalizadas',
          appointments: others,
          appointmentBuilder: (_, a) => PatientAppointmentCard(appointment: a),
        ),
      if (canceled.isNotEmpty)
        PatientAppointmentsSection<PatientAppointment>(
          title: 'Canceladas',
          appointments: canceled,
          appointmentBuilder: (_, a) => PatientAppointmentCard(appointment: a),
        ),
    ];
  }
}
