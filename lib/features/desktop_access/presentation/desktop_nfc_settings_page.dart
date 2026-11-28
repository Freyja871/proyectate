import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/widgets/full_width_scroll.dart';
import '../../nfc/data/nfc_account_repository.dart';
import '../../nfc/data/nfc_replacement_repository.dart';
import '../../nfc/domain/nfc_models.dart';

/// Windows starts the request; physical card reads stay on the patient's phone.
class DesktopNfcSettingsPage extends StatefulWidget {
  const DesktopNfcSettingsPage({super.key, this.authenticated = false});
  final bool authenticated;
  @override
  State<DesktopNfcSettingsPage> createState() => _DesktopNfcSettingsPageState();
}

class _DesktopNfcSettingsPageState extends State<DesktopNfcSettingsPage> {
  NfcCard? _card;
  bool _busy = false;
  String? _error;
  DateTime? _expires;
  @override
  void initState() {
    super.initState();
    if (widget.authenticated) _refresh();
  }

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final client = Supabase.instance.client;
      final card = await SupabaseNfcAccountRepository(client).card();
      final pending = await NfcReplacementRepository(client).pending();
      if (mounted)
        setState(() {
          _card = card;
          _expires = DateTime.tryParse(pending?['vence_en']?.toString() ?? '');
        });
    } catch (e) {
      if (mounted)
        setState(
          () => _error = e is NfcFailure
              ? e.message
              : NfcReplacementRepository.message(e),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mi tarjeta NFC')),
    body: FullWidthScroll(
      maxWidth: 600,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.phone_android_rounded, size: 64),
          const SizedBox(height: 20),
          Text(
            'Tu celular lee la tarjeta',
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          const Text(
            'Utiliza CRIPH Pacientes en un celular con NFC e internet. No necesitas configurar puertos ni claves del puente local.',
            textAlign: TextAlign.center,
          ),
          if (widget.authenticated) ...[
            const SizedBox(height: 24),
            if (_card != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    _card!.linked
                        ? 'Tarjeta vinculada · terminación ${_card!.lastDigits}'
                        : 'Todavía no tienes una tarjeta vinculada.',
                  ),
                ),
              ),
            if (_expires != null && _expires!.isAfter(DateTime.now()))
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Administración autorizó tu cambio de tarjeta. Complétalo desde Mi tarjeta NFC → Cambiar tarjeta en el celular antes de que termine el plazo de 10 minutos.',
                  ),
                ),
              ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            TextButton.icon(
              onPressed: _busy ? null : _refresh,
              icon: const Icon(Icons.refresh),
              label: Text(_busy ? 'Consultando…' : 'Actualizar estado'),
            ),
          ],
          const SizedBox(height: 24),
          Text(
            'Vincular tu primera tarjeta',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          const Text(
            '1. Entra en CRIPH Pacientes en el celular con tu correo y contraseña. Si son temporales, cambia primero la contraseña.\n\n2. Abre Mi tarjeta NFC y pulsa Vincular NFC.\n\n3. Acerca la tarjeta al celular y espera la confirmación.',
          ),
          const SizedBox(height: 24),
          Text(
            'Entrar en esta computadora',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          const Text(
            '1. Selecciona Paciente en el inicio y pulsa Iniciar con NFC.\n\n2. Escribe tu correo y solicita la lectura. Mantén abierta CRIPH Pacientes en tu celular.\n\n3. Compara el código de la computadora con el del celular, lee la tarjeta y confirma allí el acceso. La PC abrirá tu portal.',
          ),
          const SizedBox(height: 24),
          Text(
            'Cambiar tu tarjeta',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          const Text(
            'Administración autoriza el cambio desde tu ficha. En los siguientes 10 minutos, abre Mi tarjeta NFC → Cambiar tarjeta en el celular, confirma tu correo, lee la tarjeta anterior y después la nueva. Confirma el cambio. La anterior sigue activa hasta ese momento.',
          ),
          const SizedBox(height: 20),
          const Text(
            'Si la app del celular está cerrada, ábrela y pulsa Volver a intentar en la PC. Siempre puedes cancelar e iniciar con contraseña. El personal utiliza únicamente correo y contraseña.',
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => Navigator.maybePop(context),
            child: const Text('Entendido'),
          ),
        ],
      ),
    ),
  );
}
