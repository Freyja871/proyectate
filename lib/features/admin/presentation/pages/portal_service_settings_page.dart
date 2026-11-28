import '../../../../core/widgets/full_width_scroll.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Administration publishes contact details and appointment preparation.
class PortalServiceSettingsPage extends StatefulWidget {
  final String organizationId;
  const PortalServiceSettingsPage({super.key, required this.organizationId});
  @override
  State<PortalServiceSettingsPage> createState() =>
      _PortalServiceSettingsPageState();
}

class _PortalServiceSettingsPageState extends State<PortalServiceSettingsPage> {
  final _client = Supabase.instance.client;
  final _controllers = <String, TextEditingController>{};
  List<(String, String)> _records = [];
  String _kind = 'centro';
  String? _id, _error;
  bool _busy = true;
  bool _ready = false;
  static const _fields = {
    'centro': <String, String>{
      'como_agendar': 'Cómo agendar una cita',
      'citas_telefono': 'Citas · Teléfono',
      'citas_correo': 'Citas · Correo',
      'citas_horario': 'Citas · Horario',
      'indicaciones_telefono': 'Indicaciones · Teléfono',
      'indicaciones_correo': 'Indicaciones · Correo',
      'indicaciones_horario': 'Indicaciones · Horario',
      'soporte_telefono': 'Soporte · Teléfono',
      'soporte_correo': 'Soporte · Correo',
      'soporte_horario': 'Soporte · Horario',
    },
    'cita': <String, String>{
      'modalidad': 'Modalidad',
      'lugar': 'Dirección o lugar',
      'enlace': 'Enlace HTTPS de videollamada',
      'preparacion': 'Preparación indicada y documentos que debe llevar',
    },
    'paciente': <String, String>{
      'estado_alergias': 'Declaración sobre alergias',
    },
  };
  @override
  void initState() {
    super.initState();
    for (final fields in _fields.values) {
      for (final key in fields.keys) {
        _controllers[key] = TextEditingController();
      }
    }
    _switchKind('centro');
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _friendly(Object e) =>
      e is PostgrestException && (e.code == 'PGRST202' || e.code == '42883')
      ? 'Primero aplica la migración 202611030001_patient_experience.sql en Supabase.'
      : 'No se pudo completar la operación. Revisa la conexión y tu acceso de administrador.';
  Future<void> _switchKind(String kind) async {
    setState(() {
      _busy = true;
      _error = null;
      _kind = kind;
      _records = [];
      _ready = false;
      _id = null;
    });
    try {
      if (kind == 'centro') {
        _records = [(widget.organizationId, 'Atención al paciente')];
      } else if (kind == 'paciente') {
        final rows = await _client
            .from('pacientes')
            .select('id,nombre,apellidos')
            .eq('organizacion_id', widget.organizationId)
            .eq('activo', true)
            .order('nombre');
        _records = [
          for (final r in rows)
            (r['id'] as String, '${r['nombre']} ${r['apellidos']}'),
        ];
      } else {
        final rows = await _client
            .from('agenda_citas')
            .select('id,motivo,programada_en')
            .eq('organizacion_id', widget.organizationId)
            .order('programada_en', ascending: false)
            .limit(200);
        _records = [
          for (final r in rows)
            (r['id'] as String, '${r['programada_en']} · ${r['motivo']}'),
        ];
      }
      if (!mounted) return;
      _id = _records.isEmpty ? null : _records.first.$1;
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = _friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load() async {
    if (_id == null) {
      for (final c in _controllers.values) {
        c.clear();
      }
      return;
    }
    final data = await _client.rpc(
      'admin_leer_informacion_portal',
      params: {
        'p_organizacion_id': widget.organizationId,
        'p_tipo': _kind,
        'p_entidad_id': _id,
      },
    );
    if (!mounted) return;
    for (final key in _fields[_kind]!.keys) {
      _controllers[key]!.text =
          (data is Map ? data[key] : null)?.toString() ?? '';
    }
    _ready = true;
  }

  Future<void> _choose(String? id) async {
    setState(() {
      _id = id;
      _ready = false;
      _busy = true;
      _error = null;
    });
    try {
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = _friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final values = {
      for (final k in _fields[_kind]!.keys) k: _controllers[k]!.text.trim(),
    };
    if (_kind == 'paciente' && values['estado_alergias']!.isEmpty) {
      values['estado_alergias'] = 'desconocido';
    }
    if (_kind == 'cita' &&
        values['enlace']!.isNotEmpty &&
        !values['enlace']!.startsWith('https://')) {
      setState(() => _error = 'El enlace debe comenzar con https://');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _client.rpc(
        'admin_guardar_informacion_portal',
        params: {
          'p_organizacion_id': widget.organizationId,
          'p_tipo': _kind,
          'p_entidad_id': _id,
          'p_datos': values,
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Información publicada para el paciente.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = _friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Información del portal del paciente')),
    body: FullWidthListView(
      maxWidth: 800,
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Publica contactos reales, instrucciones de citas y declaraciones de alergias. Los registros clínicos de alergias existentes se conservan.',
        ),
        DropdownButtonFormField<String>(
          initialValue: _kind,
          decoration: const InputDecoration(
            labelText: 'Información a publicar',
          ),
          items: const [
            DropdownMenuItem(
              value: 'centro',
              child: Text('Contactos y cómo agendar'),
            ),
            DropdownMenuItem(
              value: 'cita',
              child: Text('Preparación de una cita'),
            ),
            DropdownMenuItem(
              value: 'paciente',
              child: Text('Declaración de alergias de un paciente'),
            ),
          ],
          onChanged: _busy ? null : (v) => _switchKind(v!),
        ),
        if (_busy) const LinearProgressIndicator(),
        if (_error != null)
          Padding(padding: const EdgeInsets.all(12), child: Text(_error!)),
        if (_kind != 'centro' && _records.isNotEmpty)
          DropdownButtonFormField<String>(
            key: ValueKey('$_kind.$_id'),
            initialValue: _id,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Selecciona el registro',
            ),
            items: [
              for (final r in _records)
                DropdownMenuItem(
                  value: r.$1,
                  child: Text(
                    r.$2,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: _busy ? null : _choose,
          ),
        if (!_busy && _records.isEmpty)
          const Text('No hay registros disponibles en esta organización.'),
        for (final field in _fields[_kind]!.entries)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: field.key == 'estado_alergias'
                ? DropdownButtonFormField<String>(
                    key: ValueKey('$_id.${_controllers[field.key]!.text}'),
                    initialValue:
                        [
                          'desconocido',
                          'refiere_ninguna',
                          'registradas',
                        ].contains(_controllers[field.key]!.text)
                        ? _controllers[field.key]!.text
                        : 'desconocido',
                    decoration: InputDecoration(labelText: field.value),
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(
                        value: 'desconocido',
                        child: Text('Sin información registrada'),
                      ),
                      DropdownMenuItem(
                        value: 'refiere_ninguna',
                        child: Text('El paciente refiere no conocer alergias'),
                      ),
                      DropdownMenuItem(
                        value: 'registradas',
                        child: Text(
                          'Alergias reportadas: revisar el detalle clínico',
                        ),
                      ),
                    ],
                    onChanged: _busy
                        ? null
                        : (v) => _controllers[field.key]!.text = v!,
                  )
                : field.key == 'modalidad'
                ? DropdownButtonFormField<String>(
                    key: ValueKey('$_id.${_controllers[field.key]!.text}'),
                    initialValue:
                        [
                          'Presencial',
                          'Videollamada',
                          'Telefónica',
                        ].contains(_controllers[field.key]!.text)
                        ? _controllers[field.key]!.text
                        : 'Por confirmar',
                    decoration: InputDecoration(labelText: field.value),
                    items: [
                      for (final v in [
                        'Por confirmar',
                        'Presencial',
                        'Videollamada',
                        'Telefónica',
                      ])
                        DropdownMenuItem(value: v, child: Text(v)),
                    ],
                    onChanged: _busy
                        ? null
                        : (v) => _controllers[field.key]!.text = v!,
                  )
                : TextField(
                    controller: _controllers[field.key],
                    enabled: !_busy && _id != null,
                    maxLength: 2000,
                    minLines: 1,
                    maxLines: 4,
                    decoration: InputDecoration(labelText: field.value),
                  ),
          ),
        FilledButton.icon(
          onPressed: _busy || _id == null || !_ready ? null : _save,
          icon: const Icon(Icons.publish_outlined),
          label: const Text('Publicar información'),
        ),
        TextButton(
          onPressed: _busy ? null : () => _switchKind(_kind),
          child: const Text('Volver a cargar'),
        ),
      ],
    ),
  );
}
