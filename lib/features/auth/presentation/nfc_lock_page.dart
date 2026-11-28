import '../../../core/widgets/full_width_scroll.dart';
import 'package:flutter/material.dart';
import '../data/nfc_access_controller.dart';
import 'nfc_access_page.dart';

class NfcLockPage extends StatefulWidget {
  const NfcLockPage({super.key});
  @override
  State<NfcLockPage> createState() => _NfcLockPageState();
}

class _NfcLockPageState extends State<NfcLockPage> {
  final _access = NfcAccessController.instance;
  @override
  void initState() {
    super.initState();
    _access.startListening();
  }

  @override
  void dispose() {
    _access.stopListening();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('CRIPH · Acceso con tarjeta')),
    body: FullWidthScroll(
      maxWidth: 520,
      centerVertically: true,
      padding: const EdgeInsets.all(24),
      child: ListenableBuilder(
        listenable: _access,
        builder: (context, _) => Card(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.nfc, size: 64),
                const SizedBox(height: 16),
                const Text(
                  'Acerca tu tarjeta NFC',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(_access.email),
                const SizedBox(height: 24),
                Text(_access.message, textAlign: TextAlign.center),
                if (_access.lastUid != null) ...[
                  const SizedBox(height: 12),
                  Text('UID recibido: ${_access.lastUid}'),
                  if (_access.lastReceipt != null)
                    Text(_access.lastReceipt!, textAlign: TextAlign.center),
                ],
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: () async {
                    _access.showLoginChoices();
                  },
                  icon: const Icon(Icons.password),
                  label: const Text('Entrar con correo y contraseña'),
                ),
                TextButton(
                  onPressed: () async {
                    _access.stopListening();
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const NfcAccessPage(),
                      ),
                    );
                    if (mounted) _access.startListening();
                  },
                  child: const Text('Configurar conexión o tarjeta'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
