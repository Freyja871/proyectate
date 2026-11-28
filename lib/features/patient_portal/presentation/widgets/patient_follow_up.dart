import '../../../../core/widgets/full_width_scroll.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../models/patient_portal_data.dart';
import 'patient_daily_overview.dart';
import 'patient_exports.dart';

class PatientFollowUpStore {
  final String scope;
  const PatientFollowUpStore(this.scope);
  static const _vault = FlutterSecureStorage();
  String get _key => 'criph.patient.followup.$scope';

  Future<List<Map<String, dynamic>>> load() async {
    final raw = await _vault.read(key: _key);
    if (raw == null) return [];
    final rows = jsonDecode(raw) as List;
    return rows.map((row) {
      final item = Map<String, dynamic>.from(row as Map);
      if (item['id'] is! String ||
          item['text'] is! String ||
          item['question'] is! bool ||
          item['done'] is! bool) {
        throw const FormatException();
      }
      return item;
    }).toList();
  }

  Future<void> save(List<Map<String, dynamic>> items) =>
      _vault.write(key: _key, value: jsonEncode(items));
}

class PatientFollowUp extends StatefulWidget {
  final PatientFollowUpStore store;
  final List<PatientAppointment> appointments;
  const PatientFollowUp({
    super.key,
    required this.store,
    this.appointments = const [],
  });
  @override
  State<PatientFollowUp> createState() => _PatientFollowUpState();
}

class _PatientFollowUpState extends State<PatientFollowUp> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true,
      _saving = false,
      _question = false,
      _failed = false,
      _exporting = false;
  String? _editingId, _due, _appointmentId, _appointmentLabel;
  int _filter = 0;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final items = await widget.store.load();
      if (mounted) setState(() => _items = items);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool> _save(List<Map<String, dynamic>> next) async {
    if (_saving) return false;
    setState(() => _saving = true);
    try {
      await widget.store.save(next);
      if (mounted) setState(() => _items = next);
      return true;
    } catch (_) {
      if (mounted) {
        _message(
          'No se pudo guardar. Tus cambios anteriores se conservan. Intenta de nuevo.',
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  void _reset() => setState(() {
    _text.clear();
    _editingId = null;
    _due = null;
    _appointmentId = null;
    _appointmentLabel = null;
  });
  Future<void> _add() async {
    if (_saving ||
        _text.text.trim().isEmpty ||
        (_editingId == null && _items.length >= 100)) {
      return;
    }
    final row = <String, dynamic>{
      'id': _editingId ?? DateTime.now().microsecondsSinceEpoch.toString(),
      'text': _text.text.trim(),
      'question': _question,
      'done': _editingId == null
          ? false
          : _items.firstWhere((i) => i['id'] == _editingId)['done'],
      if (_due != null) 'due': _due,
      if (_appointmentId != null) 'appointmentId': _appointmentId,
      if (_appointmentLabel != null) 'appointmentLabel': _appointmentLabel,
    };
    final next = _editingId == null
        ? [..._items, row]
        : [for (final i in _items) i['id'] == _editingId ? row : i];
    if (await _save(next) && mounted) {
      _reset();
      _message('Nota guardada en este dispositivo.');
    }
  }

  void _edit(Map<String, dynamic> item) {
    setState(() {
      _editingId = item['id'] as String;
      _text.text = item['text'] as String;
      _question = item['question'] as bool;
      _due = item['due'] as String?;
      _appointmentId = item['appointmentId'] as String?;
      _appointmentLabel = item['appointmentLabel'] as String?;
    });
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _remove(Map<String, dynamic> item) async {
    final index = _items.indexOf(item);
    if (!await _save(_items.where((i) => i['id'] != item['id']).toList()) ||
        !mounted) {
      return;
    }
    if (_editingId == item['id']) _reset();
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Elemento eliminado de este dispositivo.'),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () async {
            if (!mounted ||
                _saving ||
                _items.length >= 100 ||
                _items.any((i) => i['id'] == item['id'])) {
              return;
            }
            final next = [..._items]
              ..insert(index.clamp(0, _items.length), item);
            await _save(next);
          },
        ),
      ),
    );
  }

  Future<void> _date() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_due ?? '') ?? now,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (date != null && mounted) {
      setState(() => _due = date.toIso8601String().split('T').first);
    }
  }

  Future<void> _export() async {
    if (_exporting) return;
    final selected = <String>{
      for (final i in _items)
        if (i['done'] == false) i['id'] as String,
    };
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Preparar mi próxima consulta'),
          content: SizedBox(
            width: 600,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Selecciona las notas personales que quieres guardar en el PDF. Tu equipo médico no las recibe automáticamente.',
                  ),
                  for (final i in _items)
                    CheckboxListTile(
                      value: selected.contains(i['id']),
                      title: Text(i['text'] as String),
                      onChanged: (value) => update(() {
                        if (value == true) {
                          selected.add(i['id'] as String);
                        } else {
                          selected.remove(i['id']);
                        }
                      }),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.pop(context, true),
              child: const Text('Guardar PDF'),
            ),
          ],
        ),
      ),
    );
    if (accepted != true || !mounted) return;
    setState(() => _exporting = true);
    try {
      final bytes = await preparationPdf(
        _items.where((i) => selected.contains(i['id'])).toList(),
      );
      final saved = await savePatientFile(
        bytes,
        'preparacion-consulta.pdf',
        'pdf',
      );
      if (saved && mounted) {
        _message(
          'Resumen guardado. Puedes llevarlo o imprimirlo para tu consulta.',
        );
      }
    } catch (_) {
      if (mounted) _message('No se pudo crear el PDF. Tus notas se conservan.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_failed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('No se pudo abrir tu seguimiento en este dispositivo.'),
            TextButton(onPressed: _load, child: const Text('Reintentar')),
          ],
        ),
      );
    }
    final pending = _items.where((i) => i['done'] == false).length;
    final visible = _items.where(
      (i) =>
          _filter == 0 ||
          (_filter == 1 ? i['done'] == false : i['done'] == true),
    );
    return FullWidthListView(
      maxWidth: 880,
      controller: _scroll,
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Mis notas y pendientes',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        const Text(
          'Estas notas son personales. Tu equipo médico no las recibe. Se guardan protegidas para esta cuenta en este dispositivo; no aparecen en otra computadora.',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _items.isEmpty || _exporting ? null : _export,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: Text(
                _exporting ? 'Preparando PDF…' : 'Preparar mi próxima consulta',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Pendiente personal'),
              selected: !_question,
              onSelected: _saving
                  ? null
                  : (_) => setState(() => _question = false),
            ),
            ChoiceChip(
              label: const Text('Pregunta para consulta'),
              selected: _question,
              onSelected: _saving
                  ? null
                  : (_) => setState(() => _question = true),
            ),
          ],
        ),
        TextField(
          controller: _text,
          enabled: !_saving && (_items.length < 100 || _editingId != null),
          maxLength: 500,
          minLines: 1,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: _question ? 'Mi pregunta' : 'Mi pendiente',
            hintText: 'Por ejemplo: llevar mis estudios a la consulta',
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _saving ? null : _date,
              icon: const Icon(Icons.event_outlined),
              label: Text(
                _due == null
                    ? 'Fecha personal opcional'
                    : 'Fecha personal: $_due',
              ),
            ),
            if (_due != null)
              TextButton(
                onPressed: _saving ? null : () => setState(() => _due = null),
                child: const Text('Quitar fecha'),
              ),
          ],
        ),
        const Text('La fecha personal no programa una notificación.'),
        if (widget.appointments.any((a) => a.upcoming))
          DropdownButtonFormField<String>(
            key: ValueKey('appointment.$_editingId.$_appointmentId'),
            initialValue:
                widget.appointments.any(
                  (a) => a.id == _appointmentId && a.upcoming,
                )
                ? _appointmentId
                : null,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Relacionar con una cita (opcional)',
            ),
            items: [
              const DropdownMenuItem<String>(
                value: null,
                child: Text('Sin cita asociada'),
              ),
              for (final a in widget.appointments.where((a) => a.upcoming))
                DropdownMenuItem(
                  value: a.id,
                  child: Text(
                    '${patientDate(a.scheduledAt, includeTime: true)} · ${a.doctorName}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: _saving
                ? null
                : (value) => setState(() {
                    _appointmentId = value;
                    _appointmentLabel = value == null
                        ? null
                        : '${patientDate(widget.appointments.firstWhere((a) => a.id == value).scheduledAt, includeTime: true)} · ${widget.appointments.firstWhere((a) => a.id == value).doctorName}';
                  }),
          ),
        if (_appointmentLabel != null)
          Text('Cita asociada: $_appointmentLabel'),
        Wrap(
          spacing: 8,
          children: [
            FilledButton.icon(
              onPressed: _saving ? null : _add,
              icon: const Icon(Icons.save_outlined),
              label: Text(
                _saving
                    ? 'Guardando…'
                    : _editingId == null
                    ? 'Guardar en mi seguimiento'
                    : 'Guardar cambios',
              ),
            ),
            if (_editingId != null)
              TextButton(
                onPressed: _saving ? null : _reset,
                child: const Text('Cancelar edición'),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          '$pending ${pending == 1 ? 'pendiente' : 'pendientes'} · ${_items.length - pending} completados',
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final entry in [
              (0, 'Todos'),
              (1, 'Pendientes'),
              (2, 'Completados'),
            ])
              ChoiceChip(
                label: Text(entry.$2),
                selected: _filter == entry.$1,
                onSelected: (_) => setState(() => _filter = entry.$1),
              ),
          ],
        ),
        if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('No hay elementos en esta vista.'),
          ),
        if (_items.length >= 100)
          const Text('Tienes 100 elementos. Elimina uno para añadir otro.'),
        for (final item in visible)
          Card(
            key: ValueKey(item['id']),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CheckboxListTile(
                    value: item['done'] as bool,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      item['text'] as String,
                      style: TextStyle(
                        decoration: item['done'] == true
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    subtitle: Text(
                      item['done'] == true
                          ? (item['question'] == true
                                ? 'Pregunta resuelta'
                                : 'Tarea completada')
                          : (item['question'] == true
                                ? 'Marcar como resuelta'
                                : 'Marcar como completada'),
                    ),
                    onChanged: _saving
                        ? null
                        : (value) => _save([
                            for (final i in _items)
                              i['id'] == item['id']
                                  ? {...i, 'done': value ?? false}
                                  : i,
                          ]),
                  ),
                  if (item['due'] != null)
                    Text('Fecha personal: ${item['due']}'),
                  if (item['appointmentLabel'] != null)
                    Text('Cita: ${item['appointmentLabel']}'),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: _saving ? null : () => _edit(item),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Editar'),
                      ),
                      TextButton.icon(
                        onPressed: _saving ? null : () => _remove(item),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Eliminar'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
