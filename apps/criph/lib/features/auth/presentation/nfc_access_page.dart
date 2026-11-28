import 'package:flutter/material.dart';
import '../../../../core/widgets/full_width_scroll.dart';
import 'nfc_advanced_access_page.dart';
export 'nfc_lock_page.dart';

class NfcAccessPage extends StatelessWidget {
  const NfcAccessPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mi tarjeta NFC')),
    body: FullWidthScroll(
      maxWidth: 650,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              children: [
                const Icon(Icons.phone_android_rounded, size: 64),
                const SizedBox(height: 16),
                Text(
                  'Vincula una vez desde el celular',
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Abre Mi tarjeta NFC, inicia sesión y pulsa el círculo azul. Acerca tu tarjeta y espera la confirmación.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Text(
            'Para entrar en esta PC',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          const Text(
            '1. En el inicio de CRIPH, pulsa Iniciar con NFC y escribe tu correo.\n\n2. Mantén abierta la app del celular con tu cuenta iniciada. El círculo cambiará a morado para leer tu tarjeta.\n\n3. Acerca la tarjeta y comprueba que el código coincida con la PC. Confirma el acceso en el celular.',
          ),
          const SizedBox(height: 20),
          const Text(
            'Este modo funciona por internet desde casa, con Wi-Fi o datos móviles. No necesita NFC Bridge, puertos ni claves locales.',
          ),
          const SizedBox(height: 16),
          const Text(
            'Si la app está cerrada, ábrela y pulsa Volver a intentar en la PC. También puedes cancelar el proceso y entrar con contraseña.',
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => Navigator.maybePop(context),
            child: const Text('Entendido'),
          ),
          const SizedBox(height: 20),
          ExpansionTile(
            title: const Text('Lector USB e integración avanzada'),
            children: [
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Conserva el puente local para pruebas con un lector USB o el modo lector de PC del celular.',
                ),
              ),
              TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const NfcAdvancedAccessPage(),
                  ),
                ),
                child: const Text('Abrir configuración del puente'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
