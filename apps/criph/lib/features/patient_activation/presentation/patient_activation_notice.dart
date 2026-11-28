import 'package:flutter/material.dart';
import 'package:aprendiendo_flutter/core/widgets/full_width_scroll.dart';

class PatientActivationNotice extends StatelessWidget {
  const PatientActivationNotice({
    super.key,
    required this.onChangePassword,
    required this.onSignOut,
  });
  final VoidCallback onChangePassword;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: FullWidthScroll(
      maxWidth: 440,
      centerVertically: true,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_reset, size: 56),
              const SizedBox(height: 16),
              Text(
                'Bienvenido a CRIPH',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              const Text(
                'Entraste con una contraseña temporal. Elige ahora tu contraseña personal para activar tu portal.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: onChangePassword,
                child: const Text('Cambiar contraseña'),
              ),
              TextButton(
                onPressed: onSignOut,
                child: const Text('Continuar después'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
