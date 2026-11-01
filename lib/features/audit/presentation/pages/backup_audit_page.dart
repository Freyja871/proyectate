import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/criph_theme.dart';
import '../../../admin/presentation/widgets/admin_options_menu.dart';
import '../../../admin/presentation/pages/patient_management_page.dart';
import '../../../medical_record/data/personal_workspace_storage.dart';
import '../../../medical_record/data/patient_repository.dart';
import '../../../medical_record/presentation/services/prescription_file_system.dart'
    as file_system;

class BackupAuditPage extends StatefulWidget {
  const BackupAuditPage({super.key});

  @override
  State<BackupAuditPage> createState() => _BackupAuditPageState();
}

class _BackupAuditPageState extends State<BackupAuditPage> {
  final _client = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _changesFuture;
  String? _organizationId;
  Map<String, String> _actorNames = const {};
  final Set<String> _restoringIds = {};
  bool _exporting = false;

  bool get _isWindows =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  @override
  void initState() {
    super.initState();
    _changesFuture = _loadChanges();
  }

  Future<List<Map<String, dynamic>>> _loadChanges() async {
    final organizationId = await PatientRepository(
      _client,
    ).getCurrentOrganizationId();
    _organizationId = organizationId;
    final rows = await _client
        .from('registro_cambios')
        .select(
          'id, organizacion_id, tabla, registro_id, accion, actor_id, '
          'cambiado_en, antes, despues, restaurado_en, restaurado_por',
        )
        .eq('organizacion_id', organizationId)
        .order('cambiado_en', ascending: false)
        .limit(200);
    final changes = List<Map<String, dynamic>>.from(rows);
    final actorIds = changes
        .expand(
          (row) => [
            row['actor_id'] as String?,
            row['restaurado_por'] as String?,
          ],
        )
        .whereType<String>()
        .toSet()
        .toList();
    if (actorIds.isNotEmpty) {
      try {
        final names = await _client.rpc(
          'personal_nombres_por_ids',
          params: {'p_usuario_ids': actorIds},
        );
        _actorNames = {
          for (final row in List<Map<String, dynamic>>.from(names))
            row['id'] as String:
                (row['nombre_completo'] as String?)?.trim() ??
                'Personal médico',
        };
      } catch (_) {
        _actorNames = const {};
      }
    }
    return changes;
  }

  Future<void> _refresh() async {
    setState(() => _changesFuture = _loadChanges());
    try {
      await _changesFuture;
    } catch (error) {
      if (mounted) _message('No se pudo cargar el historial: $error');
    }
  }

  Future<void> _restore(Map<String, dynamic> change) async {
    final action = change['accion'] as String? ?? '';
    final table = change['tabla'] as String? ?? '';
    final operation = table == 'notas_consulta'
        ? 'crear una nueva versión de la nota con los datos anteriores'
        : action == 'DELETE'
        ? 'recrear el registro eliminado'
        : 'recuperar la versión anterior';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Recuperar datos'),
        content: Text(
          'Se va a $operation de ${_tableLabel(table)}. '
          'La operación quedará registrada en el historial.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.restore),
            label: const Text('Recuperar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final id = change['id'] as String;
    setState(() => _restoringIds.add(id));
    try {
      await _client.rpc('restaurar_cambio', params: {'p_cambio_id': id});
      await _refresh();
      if (mounted) _message('Se recuperaron los datos.');
    } catch (error) {
      if (mounted) _message('No se pudieron recuperar los datos: $error');
    } finally {
      if (mounted) setState(() => _restoringIds.remove(id));
    }
  }

  Future<void> _exportBackup() async {
    if (_exporting) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Crear respaldo de la organización'),
        content: const Text(
          'El archivo incluirá información personal y clínica, como pacientes, '
          'consultas, signos vitales, recetas, citas y el historial de cambios. '
          'Guárdalo en una ubicación privada y protegida.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.download_outlined),
            label: const Text('Crear respaldo'),
          ),
        ],
      ),
    );
    if (approved != true) return;

    setState(() => _exporting = true);
    try {
      final organizationId =
          _organizationId ??
          await PatientRepository(_client).getCurrentOrganizationId();
      final backup = await _client.rpc(
        'crear_respaldo_organizacion',
        params: {'p_organizacion_id': organizationId},
      );
      final timestamp = DateTime.now().toUtc();
      final bytes = utf8.encode(
        const JsonEncoder.withIndent('  ').convert(backup),
      );
      final fileName =
          'criph_respaldo_${timestamp.toIso8601String().replaceAll(':', '-')}.json';
      String? destination;
      if (_isWindows) {
        final initialPath = await file_system.defaultPrescriptionPath(fileName);
        if (!mounted) return;
        destination = await showDialog<String>(
          context: context,
          builder: (_) => _BackupPathDialog(initialPath: initialPath),
        );
      } else {
        final location = await getSaveLocation(
          suggestedName: fileName,
          confirmButtonText: 'Guardar respaldo',
          acceptedTypeGroups: const [
            XTypeGroup(label: 'Respaldo JSON', extensions: ['json']),
          ],
        );
        destination = location?.path;
      }
      if (destination == null || !mounted) return;
      await XFile.fromData(
        bytes,
        mimeType: 'application/json',
        name: fileName,
      ).saveTo(destination);
      if (mounted) _message('Respaldo guardado en $destination');
    } catch (error) {
      if (mounted) _message('No se pudo crear el respaldo: $error');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Respaldos y cambios'),
        actions: [
          IconButton(
            tooltip: 'Crear respaldo JSON',
            onPressed: _exporting ? null : _exportBackup,
            icon: _exporting
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_outlined),
          ),
          IconButton(
            tooltip: 'Actualizar historial',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
          AdminOptionsMenu(
            current: AdminDestination.backups,
            onSelected: (destination) async {
              if (destination == AdminDestination.patients) {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PatientManagementPage(),
                  ),
                );
              } else if (destination == AdminDestination.appearance) {
                await showCriphAppearanceSettings(context);
              } else if (destination == AdminDestination.signOut) {
                try {
                  // Se borra el historial reciente, pero se conservan las notas.
                  await PersonalWorkspaceStorage.clearRecentPatients();
                  await Supabase.instance.client.auth.signOut();
                } catch (error) {
                  if (mounted) {
                    _message('No se pudo cerrar sesión: $error');
                  }
                }
              }
            },
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _changesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _LoadError(message: '${snapshot.error}', onRetry: _refresh);
          }
          final changes = snapshot.data ?? const [];
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const _BackupInfoCard(),
                const SizedBox(height: 20),
                Text(
                  'Registro de cambios · ${changes.length}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (changes.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(
                      child: Text('Aún no hay cambios registrados.'),
                    ),
                  )
                else
                  ...changes.map((change) => _changeCard(change)),
                if (changes.length == 200)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Se muestran los 200 cambios más recientes.',
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _changeCard(Map<String, dynamic> change) {
    final action = change['accion'] as String? ?? '';
    final table = change['tabla'] as String? ?? '';
    final actorId = change['actor_id'] as String?;
    final actor =
        _actorNames[actorId] ??
        (actorId == _client.auth.currentUser?.id
            ? _client.auth.currentUser?.email
            : null) ??
        'Usuario';
    final canRestore =
        (action == 'UPDATE' || action == 'DELETE') &&
        change['restaurado_en'] == null;
    final isRestoring = _restoringIds.contains(change['id']);
    final changedFields = _changedFields(change);

    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(
                  avatar: Icon(_actionIcon(action), size: 18),
                  label: Text(_actionLabel(action)),
                ),
                Text(
                  _tableLabel(table),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text('Por: $actor'),
            Text(_formatDate(change['cambiado_en'] as String?)),
            if (changedFields.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Campos: ${changedFields.join(', ')}'),
            ],
            if (change['restaurado_en'] != null) ...[
              const SizedBox(height: 8),
              Text(
                'Recuperado por: ${_actorNames[change['restaurado_por']] ?? 'Personal médico'} · '
                '${_formatDate(change['restaurado_en'] as String?)}',
              ),
            ],
            if (canRestore) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: isRestoring ? null : () => _restore(change),
                  icon: isRestoring
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.restore),
                  label: const Text('Recuperar versión anterior'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<String> _changedFields(Map<String, dynamic> change) {
    final before = change['antes'];
    final after = change['despues'];
    final beforeMap = before is Map ? Map<String, dynamic>.from(before) : null;
    final afterMap = after is Map ? Map<String, dynamic>.from(after) : null;
    if (beforeMap == null && afterMap == null) return const [];
    final keys = <String>{...?(beforeMap?.keys), ...?(afterMap?.keys)};
    return keys
        .where(
          (key) => jsonEncode(beforeMap?[key]) != jsonEncode(afterMap?[key]),
        )
        .where((key) => key != 'id' && key != 'organizacion_id')
        .map(_fieldLabel)
        .toList()
      ..sort();
  }

  static IconData _actionIcon(String action) => switch (action) {
    'INSERT' => Icons.add_circle_outline,
    'UPDATE' => Icons.edit_outlined,
    'DELETE' => Icons.delete_outline,
    'SELECT' => Icons.visibility_outlined,
    _ => Icons.history,
  };

  static String _actionLabel(String action) => switch (action) {
    'INSERT' => 'Creación',
    'UPDATE' => 'Modificación',
    'DELETE' => 'Eliminación',
    'SELECT' => 'Consulta de historial',
    _ => action,
  };

  static String _tableLabel(String table) => switch (table) {
    'agenda_citas' => 'Cita',
    'pacientes' => 'Expediente · paciente',
    'alergias_pacientes' => 'Expediente · alergias',
    'contactos_emergencia' => 'Expediente · contacto de emergencia',
    'consultas_medicas' => 'Expediente · consulta',
    'notas_consulta' => 'Expediente · nota clínica',
    'signos_vitales' => 'Expediente · signos vitales',
    'recetas' => 'Expediente · receta',
    'detalles_receta' => 'Expediente · medicamento indicado',
    _ => table,
  };

  static String _fieldLabel(String field) => switch (field) {
    'programada_en' => 'fecha y hora',
    'estado' => 'estado',
    'medico_id' => 'médico',
    'paciente_id' => 'paciente',
    'motivo' || 'motivo_visita' => 'motivo',
    'seguimiento' => 'seguimiento',
    'diagnostico' => 'diagnóstico',
    'plan_tratamiento' => 'plan de tratamiento',
    'nota' => 'nota',
    'temperatura_c' => 'temperatura',
    'saturacion_o2' => 'saturación de oxígeno',
    'peso_kg' => 'peso',
    'estatura_cm' => 'estatura',
    'presion_sistolica' || 'presion_diastolica' => 'presión arterial',
    'nombre' || 'apellidos' => 'nombre del paciente',
    'curp' => 'CURP',
    'fecha_nacimiento' => 'fecha de nacimiento',
    'activo' => 'vigencia',
    _ => field.replaceAll('_', ' '),
  };

  static String _formatDate(String? value) {
    if (value == null) return 'Fecha desconocida';
    final date = DateTime.tryParse(value)?.toLocal();
    if (date == null) return value;
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year} · '
        '${two(date.hour)}:${two(date.minute)}';
  }
}

class _BackupInfoCard extends StatelessWidget {
  const _BackupInfoCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Cambios en citas y expedientes',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            const Text(
              'Consulta quién realizó cambios y cuándo. Si una cita o un '
              'dato del expediente se modificó o eliminó por error, puedes '
              'recuperar una versión anterior.',
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _LoadError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 42),
          const SizedBox(height: 12),
          const Text('No se pudo cargar el registro de cambios.'),
          const SizedBox(height: 8),
          const Text(
            'Si es la primera vez que abres esta pantalla, aplica en Supabase '
            'la migración 202610140006_audit_and_recovery.sql.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar'),
          ),
        ],
      ),
    ),
  );
}

class _BackupPathDialog extends StatefulWidget {
  final String initialPath;

  const _BackupPathDialog({required this.initialPath});

  @override
  State<_BackupPathDialog> createState() => _BackupPathDialogState();
}

class _BackupPathDialogState extends State<_BackupPathDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialPath);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Guardar respaldo JSON'),
    content: SizedBox(
      width: 520,
      child: TextField(
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Ruta del archivo',
          border: OutlineInputBorder(),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton.icon(
        onPressed: () {
          final path = _controller.text.trim();
          if (path.isNotEmpty) Navigator.pop(context, path);
        },
        icon: const Icon(Icons.save_outlined),
        label: const Text('Guardar'),
      ),
    ],
  );
}
