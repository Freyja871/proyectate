import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/widgets/full_width_scroll.dart';
import '../../../patient_activation/data/patient_activation_repository.dart';
import 'patient_portal_access_page.dart';

class PatientInvitationPage extends StatefulWidget {
  const PatientInvitationPage({
    super.key,
    required this.organizationId,
    required this.patientId,
    required this.patientName,
  });
  final String organizationId, patientId, patientName;
  @override
  State<PatientInvitationPage> createState() => _PatientInvitationPageState();
}

class _PatientInvitationPageState extends State<PatientInvitationPage> {
  final _email = TextEditingController();
  final _form = GlobalKey<FormState>();
  late final _repository = PatientActivationRepository(
    Supabase.instance.client,
  );
  Map<String, dynamic>? _status;
  String? _password, _message;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _busy = true);
    try {
      final status = await _repository.status(
        widget.organizationId,
        widget.patientId,
      );
      if (!mounted) return;
      setState(() {
        _status = status;
        _email.text = status['correo'] as String? ?? '';
      });
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _message = 'No se pudo cargar el acceso. Comprueba la conexión.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _password = null;
      _message = null;
    });
    try {
      final result = await _repository.temporaryAccess(
        widget.organizationId,
        widget.patientId,
        _email.text,
      );
      if (!mounted) return;
      setState(() {
        _password = result['password'] as String;
        _message =
            'Entrega estos datos al paciente. La contraseña temporal vence en 24 horas.';
      });
      await _load();
    } on ActivationFailure catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'No se pudo crear el acceso. Intenta de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Acceso del paciente')),
    body: FullWidthScroll(
      maxWidth: 620,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.patientName,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            Text(
              _status?['activa'] == true
                  ? 'Cuenta vinculada y activa'
                  : _status?['pendiente'] == true
                  ? 'Pendiente de activar por el paciente'
                  : 'Crear acceso a CRIPH Pacientes',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              enabled: !_busy && _status?['activa'] != true,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Correo del paciente',
              ),
              validator: (value) =>
                  RegExp(
                    r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                  ).hasMatch(value?.trim() ?? '')
                  ? null
                  : 'Escribe un correo válido.',
            ),
            const SizedBox(height: 16),
            if (_status?['activa'] != true)
              FilledButton.icon(
                onPressed: _busy ? null : _create,
                icon: const Icon(Icons.key_outlined),
                label: Text(
                  _status?['pendiente'] == true
                      ? 'Generar nueva contraseña temporal'
                      : 'Crear acceso temporal',
                ),
              ),
            if (_password != null) ...[
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Contraseña temporal'),
                      SelectableText(_password!),
                      TextButton.icon(
                        icon: const Icon(Icons.copy),
                        label: const Text('Copiar datos de acceso'),
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(
                              text:
                                  'CRIPH Pacientes\nCorreo: ${_email.text}\nContraseña temporal: $_password',
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (_message != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(_message!),
              ),
            if (_busy) const LinearProgressIndicator(),
            const SizedBox(height: 16),
            const Text(
              'El paciente entra con estos datos, elige su contraseña personal y vincula su tarjeta NFC.',
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PatientPortalAccessPage(
                            organizationId: widget.organizationId,
                            patientId: widget.patientId,
                            patientName: widget.patientName,
                          ),
                        ),
                      );
                      if (mounted) await _load();
                    },
              child: const Text(
                'Administración · Vincular una cuenta existente',
              ),
            ),
            TextButton(
              onPressed: _busy ? null : _load,
              child: const Text('Actualizar estado'),
            ),
          ],
        ),
      ),
    ),
  );
}
