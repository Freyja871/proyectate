import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:aprendiendo_flutter/core/widgets/full_width_scroll.dart';
import 'package:aprendiendo_flutter/features/patient_activation/data/patient_activation_repository.dart';

class PatientActivationPage extends StatefulWidget {
  const PatientActivationPage({
    super.key,
    required this.onCompleted,
    required this.onSignOut,
    this.firstAccess = true,
  });
  final Future<void> Function(String password) onCompleted;
  final Future<void> Function() onSignOut;
  final bool firstAccess;
  @override
  State<PatientActivationPage> createState() => _PatientActivationPageState();
}

class _PatientActivationPageState extends State<PatientActivationPage> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController(),
      _confirmation = TextEditingController();
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _complete() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final value = _password.text;
      if (widget.firstAccess) {
        await PatientActivationRepository(
          Supabase.instance.client,
        ).complete(value);
      } else {
        await Supabase.instance.client.auth.updateUser(
          UserAttributes(password: value),
        );
      }
      await widget.onCompleted(value);
    } on ActivationFailure catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'No se pudo activar la cuenta. Revisa tu conexión y vuelve a intentar.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.firstAccess ? 'Activa tu cuenta' : 'Cambiar contraseña',
      ),
    ),
    body: FullWidthScroll(
      maxWidth: 440,
      centerVertically: true,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.lock_reset, size: 60),
            const SizedBox(height: 16),
            Text(
              'Elige tu contraseña personal',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Text(
              widget.firstAccess
                  ? 'Ya comprobamos tu acceso temporal. Crea una contraseña para continuar a tu portal y vincular NFC.'
                  : 'Elige una nueva contraseña para tu cuenta de CRIPH Pacientes.',
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _password,
              obscureText: true,
              enabled: !_busy,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Nueva contraseña'),
              validator: (value) =>
                  (value?.length ?? 0) < 12 || value!.length > 128
                  ? 'Usa entre 12 y 128 caracteres.'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirmation,
              obscureText: true,
              enabled: !_busy,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Confirmar contraseña',
              ),
              validator: (value) => value != _password.text
                  ? 'Las contraseñas no coinciden.'
                  : null,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _complete,
              child: Text(
                _busy
                    ? 'Activando…'
                    : (widget.firstAccess
                          ? 'Guardar contraseña y continuar'
                          : 'Guardar nueva contraseña'),
              ),
            ),
            if (_message != null) Text(_message!),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => widget.firstAccess
                        ? widget.onSignOut()
                        : Navigator.maybePop(context),
              child: Text(
                widget.firstAccess ? 'Salir y continuar después' : 'Cancelar',
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
