import 'package:flutter/material.dart';

/// An optional invitation shown after a patient enters with their password.
class NfcLinkInvitation extends StatelessWidget {
  const NfcLinkInvitation({
    super.key,
    required this.onLink,
    required this.onDismiss,
    this.description,
  });

  final String? description;
  final VoidCallback? onLink;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final card = Card(
      color: colors.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.nfc, color: colors.onPrimaryContainer, size: 28),
            const SizedBox(height: 8),
            Text(
              'Vincula tu tarjeta NFC',
              style: theme.textTheme.titleLarge?.copyWith(
                color: colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              description ??
                  'Acerca tu tarjeta para entrar más rápido en este celular la próxima vez.',
              style: TextStyle(color: colors.onPrimaryContainer),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                FilledButton.icon(
                  onPressed: onLink,
                  icon: const Icon(Icons.nfc),
                  label: const Text('Vincular NFC'),
                ),
                TextButton(onPressed: onDismiss, child: const Text('Ahora no')),
              ],
            ),
          ],
        ),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return card;
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      tween: Tween(begin: 0.0, end: 1.0),
      child: card,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - value)),
          child: child,
        ),
      ),
    );
  }
}
