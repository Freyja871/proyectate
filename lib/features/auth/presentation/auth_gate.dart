import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/criph_theme.dart';
import '../../admin/presentation/pages/patient_management_page.dart';
import '../../medical_record/data/personal_workspace_storage.dart';
import '../../medical_record/presentation/pages/medical_record_page.dart';
import '../data/nfc_access_controller.dart';
import '../data/nfc_bridge_client.dart';
import '../data/password_sign_in.dart';
import 'nfc_access_page.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _nfc = NfcAccessController.instance;
  String? _loadedUserId;
  Future<Map<String, dynamic>?>? _membershipFuture;
  bool _entryRequired = false;

  @override
  void initState() {
    super.initState();
    // Preserve the entry screen for a restored session independently of NFC.
    _entryRequired = Supabase.instance.client.auth.currentSession != null;
    _nfc.addListener(_onNfcChanged);
  }

  void _onNfcChanged() {
    if (mounted) {
      setState(() {
        if (_nfc.canLock &&
            !_nfc.locked &&
            !_nfc.awaitingEntry &&
            !_nfc.pairing) {
          _entryRequired = false;
        }
        _loadedUserId = null;
        _membershipFuture = null;
      });
    }
  }

  void _passwordSignedIn() {
    if (mounted) setState(() => _entryRequired = false);
  }

  @override
  void dispose() {
    _nfc.removeListener(_onNfcChanged);
    super.dispose();
  }

  Future<Map<String, dynamic>?> _membershipFor(String userId) {
    if (_loadedUserId != userId) {
      _loadedUserId = userId;
      var query = Supabase.instance.client
          .from('membresias')
          .select('organizacion_id, rol')
          .eq('usuario_id', userId)
          .eq('activa', true);
      if (_nfc.organizationId != null) {
        query = query.eq('organizacion_id', _nfc.organizationId!);
      }
      _membershipFuture = query.limit(1).maybeSingle();
    }
    return _membershipFuture!;
  }

  @override
  Widget build(BuildContext context) {
    final client = Supabase.instance.client;

    if (_nfc.pairing) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_nfc.canLock && _nfc.locked && client.auth.currentSession != null) {
      return const NfcLockPage();
    }
    if (_entryRequired || (_nfc.canLock && _nfc.awaitingEntry)) {
      return LoginPage(onSignedIn: _passwordSignedIn);
    }

    return StreamBuilder<AuthState>(
      stream: client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final user = client.auth.currentUser;
        if (user == null) {
          _scheduleAppearanceUpdate(userId: null, role: null);
          _loadedUserId = null;
          _membershipFuture = null;
          return LoginPage(onSignedIn: _passwordSignedIn);
        }
        _scheduleAppearanceUpdate(userId: user.id);

        return FutureBuilder<Map<String, dynamic>?>(
          future: _membershipFor(user.id),
          builder: (context, membershipSnapshot) {
            if (membershipSnapshot.connectionState != ConnectionState.done) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            if (membershipSnapshot.hasError) {
              return _AccessProblem(
                message: 'No se pudo cargar el rol de tu cuenta. Revisa la conexión y vuelve a iniciar sesión.',
              );
            }

            final membership = membershipSnapshot.data;
            final organizationId = membership?['organizacion_id'] as String?;
            final role = membership?['rol'] as String?;
            if (organizationId == null || role == null) {
              return const _AccessProblem(
                message: 'Tu usuario no tiene una membresía activa con un rol asignado. Contacta a administración.',
              );
            }

            switch (role.toLowerCase()) {
              case 'medico':
                _scheduleAppearanceUpdate(userId: user.id, role: role);
                return const MedicalRecordPage();
              case 'enfermeria':
                _scheduleAppearanceUpdate(userId: user.id, role: role);
                return const MedicalRecordPage(isNurse: true);
              case 'admin':
                _scheduleAppearanceUpdate(userId: user.id, role: role);
                return const PatientManagementPage();
              default:
                return _AccessProblem(
                  message:
                      'Tu rol ($role) todavía no tiene un panel habilitado en la app.',
                );
            }
          },
        );
      },
    );
  }

  void _scheduleAppearanceUpdate({required String? userId, String? role}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final appearance = CriphThemeController.instance;
      unawaited(appearance.loadForUser(userId));
      appearance.setRole(role);
    });
  }
}

class _AccessProblem extends StatelessWidget {
  final String message;

  const _AccessProblem({required this.message});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 48),
                const SizedBox(height: 16),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () async {
                    // Se borra el historial reciente, pero se conservan las notas.
                    await PersonalWorkspaceStorage.clearRecentPatients();
                    await Supabase.instance.client.auth.signOut();
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text('Cerrar sesión'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LoginPage extends StatefulWidget {
  final VoidCallback? onSignedIn;

  const LoginPage({super.key, this.onSignedIn});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  bool _showPassword = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn({bool useWindowsPrompt = false}) async {
    if (_loading) return;
    // Remove messages from previous NFC clicks before starting password auth.
    ScaffoldMessenger.of(context).clearSnackBars();
    final email = _emailController.text.trim().toLowerCase();
    final password = useWindowsPrompt ? '' : _passwordController.text;
    final onSignedIn = widget.onSignedIn;
    if (email.isEmpty || (!useWindowsPrompt && password.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escribe tu correo y contraseña.')),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      await signInCriphWithPassword(
        email: email,
        password: password,
        useWindowsPrompt: useWindowsPrompt,
      );
      onSignedIn?.call();
      NfcAccessController.instance.passwordAuthenticated();
    } on PasswordSignInCancelled {
      // Cancelling Windows' input dialog is not an authentication failure.
    } on PasswordSignInException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
            action: SnackBarAction(
              label: 'Ver detalle',
              onPressed: () => _showAccessDetails(error),
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo iniciar sesión.')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showAccessDetails(PasswordSignInException error) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Detalle del acceso con correo'),
        content: SelectableText(error.supportDetails),
        actions: [
          if (windowsCredentialInputAvailable)
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _signIn(useWindowsPrompt: true);
              },
              child: const Text('Ingresar desde Windows'),
            ),
          TextButton(
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: error.supportDetails),
              );
              if (dialogContext.mounted) Navigator.of(dialogContext).pop();
            },
            child: const Text('Copiar diagnóstico'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_hospital,
                      size: 54,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'CRIPH',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 24),
                    const Text('Acceso con correo y contraseña'),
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
                            _showPassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _loading ? null : _signIn,
                        child: Text(
                          _loading ? 'Ingresando...' : 'Iniciar sesión',
                        ),
                      ),
                    ),
                    if (NfcAccessController.supported)
                      ListenableBuilder(
                        listenable: NfcAccessController.instance,
                        builder: (context, _) {
                          final nfc = NfcAccessController.instance;
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(height: 16),
                              const Divider(),
                              const Text('Acceso NFC (opcional)'),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: _loading || !nfc.canLock
                                    ? null
                                    : () {
                                        try {
                                          nfc.beginNfcLogin();
                                        } on NfcBridgeException catch (error) {
                                          ScaffoldMessenger.of(context)
                                            ..clearSnackBars()
                                            ..showSnackBar(
                                              SnackBar(
                                                content: Text(error.message),
                                              ),
                                            );
                                        }
                                      },
                                icon: const Icon(Icons.nfc),
                                label: const Text('Iniciar con NFC'),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                !nfc.paired
                                    ? 'Puedes iniciar sesión con correo y contraseña sin vincular una tarjeta.'
                                    : !nfc.canLock
                                    ? 'Inicia sesión con correo y contraseña para reactivar tu tarjeta.'
                                    : 'También puedes entrar con tu tarjeta vinculada.',
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              TextButton.icon(
                                onPressed: _loading
                                    ? null
                                    : () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => const NfcAccessPage(),
                                        ),
                                      ),
                                icon: const Icon(Icons.settings_outlined),
                                label: const Text('Configurar NFC'),
                              ),
                            ],
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
