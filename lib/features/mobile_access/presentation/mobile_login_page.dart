import 'package:flutter/material.dart';
import 'package:aprendiendo_flutter/core/widgets/full_width_scroll.dart';
import 'package:aprendiendo_flutter/features/mobile_access/application/mobile_access_controller.dart';

class MobileLoginPage extends StatefulWidget {
  const MobileLoginPage({
    super.key,
    required this.access,
    required this.onNfc,
    required this.showPassword,
    required this.onShowPassword,
  });

  final MobileAccessController access;
  final VoidCallback onNfc;
  final bool showPassword;
  final ValueChanged<bool> onShowPassword;

  @override
  State<MobileLoginPage> createState() => _MobileLoginPageState();
}

class _MobileLoginPageState extends State<MobileLoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _passwordVisible = false;
  String? _knownAccount;

  @override
  void initState() {
    super.initState();
    _adoptAccount();
  }

  @override
  void didUpdateWidget(covariant MobileLoginPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _adoptAccount();
  }

  void _adoptAccount() {
    final account = widget.access.account;
    if (_knownAccount == account?.id) return;
    _knownAccount = account?.id;
    if (account != null) _email.text = account.email;
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escribe tu correo y contraseña.')),
      );
      return;
    }
    FocusScope.of(context).unfocus();
    final password = _password.text;
    _password.clear();
    await widget.access.signIn(_email.text, password);
  }

  void _hidePassword() {
    _password.clear();
    _passwordVisible = false;
    widget.onShowPassword(false);
  }

  @override
  Widget build(BuildContext context) {
    final access = widget.access;
    final nfcLabel = access.card?.linked == false
        ? 'Vincular NFC'
        : 'Iniciar con NFC';
    return Scaffold(
      body: FullWidthScroll(
        maxWidth: 440,
        centerVertically: true,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset(
                'assets/branding/criph_cat.png',
                width: 100,
                height: 100,
                semanticLabel: 'Logo de CRIPH Pacientes',
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'CRIPH Pacientes',
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text('Tu salud, contigo'),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: access.busy ? null : widget.onNfc,
                icon: const Icon(Icons.nfc),
                label: Text(nfcLabel),
              ),
            ),
            const SizedBox(height: 10),
            if (widget.showPassword)
              _passwordForm(access)
            else
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: access.busy
                      ? null
                      : () => widget.onShowPassword(true),
                  icon: const Icon(Icons.mail_outline),
                  label: const Text('Iniciar sesión con correo y contraseña'),
                ),
              ),
            if (access.message != null) ...[
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Text(access.message!, textAlign: TextAlign.center),
              ),
            ],
            if (access.needsEntryRecovery)
              TextButton(
                onPressed: access.busy ? null : access.initialize,
                child: const Text('Volver a comprobar acceso NFC'),
              ),
            if (access.account != null)
              TextButton(
                onPressed: access.busy
                    ? null
                    : () async {
                        await access.signOut();
                        if (!mounted || access.account != null) return;
                        _email.clear();
                        _password.clear();
                        widget.onShowPassword(true);
                      },
                child: const Text('Usar otra cuenta'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _passwordForm(MobileAccessController access) => AutofillGroup(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        TextField(
          controller: _email,
          enabled: !access.busy,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.username],
          decoration: const InputDecoration(
            labelText: 'Correo',
            prefixIcon: Icon(Icons.email_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          enabled: !access.busy,
          obscureText: !_passwordVisible,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.password],
          onSubmitted: (_) => access.busy ? null : _login(),
          decoration: InputDecoration(
            labelText: 'Contraseña',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              tooltip: _passwordVisible
                  ? 'Ocultar contraseña'
                  : 'Mostrar contraseña',
              onPressed: () =>
                  setState(() => _passwordVisible = !_passwordVisible),
              icon: Icon(
                _passwordVisible ? Icons.visibility_off : Icons.visibility,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: access.busy ? null : _login,
          child: Text(access.busy ? 'Comprobando acceso…' : 'Iniciar sesión'),
        ),
        TextButton(
          onPressed: access.busy ? null : _hidePassword,
          child: const Text('Ocultar formulario'),
        ),
      ],
    ),
  );
}
