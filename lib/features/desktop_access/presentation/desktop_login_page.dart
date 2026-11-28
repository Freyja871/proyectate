import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/widgets/full_width_scroll.dart';
import '../../auth/data/password_sign_in.dart';
import '../application/desktop_access_controller.dart';
import '../data/desktop_access_repository.dart';

class DesktopLoginPage extends StatefulWidget {
  const DesktopLoginPage({
    super.key,
    required this.access,
    required this.onNfc,
    required this.onNfcSettings,
    this.externalBusy = false,
  });
  final DesktopAccessController access;
  final Future<void> Function(String email) onNfc;
  final VoidCallback onNfcSettings;
  final bool externalBusy;
  @override
  State<DesktopLoginPage> createState() => _DesktopLoginPageState();
}

class _DesktopLoginPageState extends State<DesktopLoginPage> {
  final _emailController = TextEditingController(),
      _passwordController = TextEditingController();
  bool _showPassword = false;
  bool get _loading => widget.access.busy || widget.externalBusy;
  bool get _patientAccess => widget.access.audience == DesktopAudience.patient;
  void _select(bool patient) {
    _passwordController.clear();
    setState(() => _showPassword = false);
    widget.access.select(
      patient ? DesktopAudience.patient : DesktopAudience.staff,
    );
  }

  Future<void> _signIn({bool useWindowsPrompt = false}) async {
    if (_loading) return;
    await widget.access.signIn(
      _emailController.text.trim(),
      _passwordController.text,
      windowsPrompt: useWindowsPrompt,
    );
    if (mounted) _passwordController.clear();
  }

  Future<void> _showDetails() async {
    final details = widget.access.diagnostic;
    if (details == null) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Detalle del acceso con correo'),
        content: SelectableText(details.supportDetails),
        actions: [
          if (windowsCredentialInputAvailable)
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _signIn(useWindowsPrompt: true);
              },
              child: const Text('Ingresar desde Windows'),
            ),
          TextButton(
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: details.supportDetails),
              );
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            child: const Text('Copiar diagnóstico'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FullWidthScroll(
        maxWidth: 420,
        centerVertically: true,
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.asset(
                    'assets/branding/criph_cat.png',
                    width: 112,
                    height: 112,
                    fit: BoxFit.cover,
                    semanticLabel: 'Logo de CRIPH, gato sobre el césped',
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'CRIPH',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 24),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('Paciente')),
                    ButtonSegment(value: false, label: Text('Personal')),
                  ],
                  selected: {_patientAccess},
                  onSelectionChanged: _loading
                      ? null
                      : (value) => _select(value.single),
                ),
                const SizedBox(height: 16),
                Text(
                  _patientAccess
                      ? 'Acceso de pacientes'
                      : 'Personal: correo y contraseña',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _emailController,
                  enabled: !_loading,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.username],
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Correo',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _passwordController,
                  enabled: !_loading,
                  keyboardType: TextInputType.visiblePassword,
                  textInputAction: TextInputAction.done,
                  obscureText: !_showPassword,
                  autocorrect: false,
                  enableSuggestions: false,
                  smartDashesType: SmartDashesType.disabled,
                  smartQuotesType: SmartQuotesType.disabled,
                  autofillHints: const [AutofillHints.password],
                  onSubmitted: (_) => _signIn(),
                  decoration: InputDecoration(
                    labelText: 'Contraseña',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: _showPassword
                          ? 'Ocultar contraseña'
                          : 'Mostrar contraseña',
                      onPressed: () =>
                          setState(() => _showPassword = !_showPassword),
                      icon: Icon(
                        _showPassword ? Icons.visibility_off : Icons.visibility,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _loading ? null : _signIn,
                    child: Text(_loading ? 'Ingresando...' : 'Iniciar sesión'),
                  ),
                ),
                if (_patientAccess) ...[
                  const SizedBox(height: 16),
                  const Divider(),
                  const Text('Acceso NFC para pacientes (opcional)'),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _loading
                        ? null
                        : () => widget.onNfc(_emailController.text.trim()),
                    icon: const Icon(Icons.nfc),
                    label: const Text('Iniciar con NFC'),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Puedes iniciar sesión con correo y contraseña sin vincular una tarjeta.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: _loading ? null : widget.onNfcSettings,
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text('Configurar NFC'),
                  ),
                ],
                if (widget.access.error != null) ...[
                  const SizedBox(height: 16),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      widget.access.error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                  if (widget.access.diagnostic != null)
                    TextButton(
                      onPressed: _showDetails,
                      child: const Text('Ver detalle'),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
