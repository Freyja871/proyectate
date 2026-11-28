import 'package:flutter/material.dart';
import 'package:aprendiendo_flutter/core/widgets/full_width_scroll.dart';
import 'package:aprendiendo_flutter/features/mobile_access/application/mobile_access_controller.dart';
import 'package:aprendiendo_flutter/features/nfc/domain/nfc_models.dart';

class NfcAccountPage extends StatelessWidget {
  const NfcAccountPage({
    super.key,
    required this.access,
    required this.onScan,
    this.onReplace,
  });
  final VoidCallback? onReplace;
  final MobileAccessController access;
  final Future<bool> Function(NfcScanPurpose) onScan;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mi tarjeta NFC')),
    body: FullWidthScroll(
      maxWidth: 480,
      child: ListenableBuilder(
        listenable: access,
        builder: (context, _) {
          if (access.account?.patientOnly != true) {
            return const Text('El personal ingresa con correo y contraseña.');
          }
          final card = access.card;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(
                card?.linked == true ? Icons.verified_user_outlined : Icons.nfc,
                size: 64,
              ),
              const SizedBox(height: 16),
              Text(access.account!.email, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              if (card != null) ...[
                Text(
                  card.linked
                      ? 'Tu tarjeta está lista'
                      : 'Vincula tu primera tarjeta',
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  card.linked
                      ? 'Tarjeta terminada en ${card.lastDigits}. Al volver a abrir CRIPH podrás entrar con ella.'
                      : 'Pulsa Vincular NFC y acerca la tarjeta a la parte trasera del celular. Necesitas internet.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: access.busy
                      ? null
                      : () async {
                          final success = await onScan(
                            card.linked
                                ? NfcScanPurpose.unlock
                                : NfcScanPurpose.link,
                          );
                          if (success && card.linked && context.mounted) {
                            Navigator.maybePop(context);
                          }
                        },
                  icon: const Icon(Icons.nfc),
                  label: Text(card.linked ? 'Iniciar con NFC' : 'Vincular NFC'),
                ),
              ] else ...[
                Text(
                  access.cardError ?? 'No se pudo consultar la tarjeta.',
                  textAlign: TextAlign.center,
                ),
                TextButton(
                  onPressed: access.busy ? null : access.refreshCard,
                  child: const Text('Volver a consultar'),
                ),
              ],
              if (card?.linked == true)
                OutlinedButton.icon(
                  onPressed: access.busy ? null : onReplace,
                  icon: const Icon(Icons.swap_horiz),
                  label: const Text('Cambiar tarjeta'),
                ),
              const SizedBox(height: 24),
              const Text(
                'Tu acceso con contraseña sigue disponible. La tarjeta no contiene tu expediente ni tu contraseña.',
              ),
              const SizedBox(height: 16),
              const Text(
                'Para entrar en la PC: pulsa Iniciar con NFC en la computadora y mantén esta app abierta. Recibirás una solicitud para comparar códigos y leer tu tarjeta.',
              ),
            ],
          );
        },
      ),
    ),
  );
}
