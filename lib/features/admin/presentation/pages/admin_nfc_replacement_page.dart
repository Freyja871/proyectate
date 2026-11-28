import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/widgets/full_width_scroll.dart';
import '../../../nfc/data/nfc_replacement_repository.dart';

class AdminNfcReplacementPage extends StatefulWidget {
  const AdminNfcReplacementPage({
    super.key,
    required this.organizationId,
    required this.patientId,
    required this.patientName,
  });
  final String organizationId, patientId, patientName;
  @override
  State<AdminNfcReplacementPage> createState() =>
      _AdminNfcReplacementPageState();
}

class _AdminNfcReplacementPageState extends State<AdminNfcReplacementPage> {
  final _email = TextEditingController();
  bool _busy = false, _done = false;
  String? _error;
  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _authorize() async {
    if (!_email.text.contains('@')) {
      setState(() => _error = 'Escribe el correo del paciente.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await NfcReplacementRepository(
        Supabase.instance.client,
      ).authorize(widget.organizationId, widget.patientId, _email.text);
      if (mounted) setState(() => _done = true);
    } catch (e) {
      if (mounted) setState(() => _error = NfcReplacementRepository.message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Cambiar NFC')),
    body: FullWidthScroll(
      maxWidth: 480,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.swap_horiz, size: 64),
          const SizedBox(height: 24),
          Text(
            widget.patientName,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          const Text(
            'Confirma el correo de la cuenta vinculada. El paciente realizará las lecturas en CRIPH Pacientes desde su celular.',
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _email,
            enabled: !_busy && !_done,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Correo del paciente',
              prefixIcon: Icon(Icons.email_outlined),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 24),
          if (!_done)
            FilledButton.icon(
              onPressed: _busy ? null : _authorize,
              icon: const Icon(Icons.verified_user_outlined),
              label: Text(_busy ? 'Autorizando…' : 'Autorizar cambio'),
            ),
          if (_done)
            const Text(
              'Cambio autorizado durante 10 minutos.\n\nEn el celular: abre Mi tarjeta NFC → Cambiar tarjeta, confirma tu correo y acerca primero la tarjeta anterior y después la nueva.\n\nLa tarjeta anterior sigue activa hasta confirmar el cambio.',
            ),
        ],
      ),
    ),
  );
}
