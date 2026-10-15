import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../models/patient_record.dart';
import '../services/prescription_file_system.dart' as file_system;
import '../services/prescription_pdf_service.dart';

class PrescriptionActions extends StatefulWidget {
  final PatientRecord patient;
  final ConsultationRecord consultation;
  final PrescriptionPdfService pdfService;

  const PrescriptionActions({
    super.key,
    required this.patient,
    required this.consultation,
    this.pdfService = const PrescriptionPdfService(),
  });

  @override
  State<PrescriptionActions> createState() => _PrescriptionActionsState();
}

class _PrescriptionActionsState extends State<PrescriptionActions> {
  bool _busy = false;
  String _status = '';

  bool get _isWindows =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _run(print: true),
              icon: const Icon(Icons.print_outlined),
              label: const Text('Imprimir receta'),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _run(print: false),
              icon: const Icon(Icons.download_outlined),
              label: const Text('Descargar PDF'),
            ),
          ],
        ),
        if (_busy)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(_status)),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _run({required bool print}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = 'Preparando receta…';
    });
    try {
      if (print) {
        _setStatus('Generando PDF…');
        final bytes = await widget.pdfService.build(
          patient: widget.patient,
          consultation: widget.consultation,
        );
        if (!mounted) return;
        _setStatus('Abriendo opciones de impresión…');
        await Printing.layoutPdf(name: _fileName, onLayout: (_) async => bytes);
      } else {
        await _download();
      }
    } on TimeoutException catch (error) {
      _showMessage(error.message ?? 'La operación tardó demasiado.');
    } catch (error) {
      _showMessage('No se pudo preparar la receta: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _download() async {
    final fileName = _fileName;
    String? destination;
    if (_isWindows) {
      _setStatus('Elige dónde guardar la receta…');
      final initialPath = await file_system.defaultPrescriptionPath(fileName);
      if (!mounted) return;
      destination = await showDialog<String>(
        context: context,
        builder: (_) => _PrescriptionSaveDialog(initialPath: initialPath),
      );
      if (destination == null || !mounted) return;
      if (await file_system.prescriptionFileExists(destination)) {
        if (!mounted) return;
        final overwrite = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('El archivo ya existe'),
            content: Text('¿Quieres reemplazar este PDF?\n\n$destination'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Reemplazar'),
              ),
            ],
          ),
        );
        if (overwrite != true) return;
      }
    } else if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      _setStatus('Elige dónde guardar la receta…');
      final location = await getSaveLocation(
        suggestedName: fileName,
        confirmButtonText: 'Guardar',
        acceptedTypeGroups: const [
          XTypeGroup(label: 'PDF', extensions: ['pdf']),
        ],
      );
      if (location == null) return;
      destination = location.path;
    }

    if (!mounted) return;
    _setStatus('Generando PDF…');
    final bytes = await widget.pdfService.build(
      patient: widget.patient,
      consultation: widget.consultation,
    );
    if (!mounted) return;
    if (destination != null) {
      _setStatus('Guardando PDF…');
      await XFile.fromData(
        bytes,
        mimeType: 'application/pdf',
        name: fileName,
      ).saveTo(destination);
      _showMessage('Receta guardada en $destination');
    } else {
      _setStatus('Abriendo opciones para guardar o compartir…');
      final shared = await Printing.sharePdf(
        bytes: bytes,
        filename: fileName,
        subject: 'Receta médica de ${widget.patient.name}',
      );
      if (shared) _showMessage('PDF listo para guardar o compartir.');
    }
  }

  String get _fileName {
    final name = widget.patient.name.trim().replaceAll(
      RegExp(r'[^A-Za-z0-9_-]+'),
      '_',
    );
    final id = widget.consultation.id ?? 'consulta';
    final suffix = id.length > 8 ? id.substring(0, 8) : id;
    return 'receta_${name}_$suffix.pdf';
  }

  void _setStatus(String status) {
    if (mounted) setState(() => _status = status);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _PrescriptionSaveDialog extends StatefulWidget {
  final String initialPath;

  const _PrescriptionSaveDialog({required this.initialPath});

  @override
  State<_PrescriptionSaveDialog> createState() =>
      _PrescriptionSaveDialogState();
}

class _PrescriptionSaveDialogState extends State<_PrescriptionSaveDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _path = TextEditingController(text: widget.initialPath);

  @override
  void dispose() {
    _path.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    var path = _path.text.trim();
    if (!path.toLowerCase().endsWith('.pdf')) path = '$path.pdf';
    Navigator.pop(context, path);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Guardar receta PDF'),
      content: SizedBox(
        width: 560,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Confirma la ruta propuesta o escribe otra carpeta y nombre de archivo.',
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _path,
                autofocus: true,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Ruta completa del PDF',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final path = value?.trim() ?? '';
                  if (!RegExp(r'^[A-Za-z]:[\\/]').hasMatch(path) &&
                      !path.startsWith(r'\\')) {
                    return 'Escribe una ruta completa, por ejemplo C:\\Usuarios\\receta.pdf';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const Text('Guardar')),
      ],
    );
  }
}
