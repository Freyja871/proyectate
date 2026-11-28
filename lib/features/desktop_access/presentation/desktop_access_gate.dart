import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../admin/presentation/pages/patient_management_page.dart';
import '../../auth/presentation/nfc_remote_login_page.dart';
import '../../medical_record/presentation/pages/medical_record_page.dart';
import '../../mobile_access/presentation/mobile_session_navigator.dart';
import '../../mobile_access/presentation/nfc_link_invitation.dart';
import '../../nfc/data/nfc_account_repository.dart';
import '../../nfc/domain/nfc_models.dart';
import '../../patient_activation/presentation/patient_activation_notice.dart';
import '../../patient_activation/presentation/patient_activation_page.dart';
import '../../patient_portal/presentation/pages/patient_home_page.dart';
import '../application/desktop_access_controller.dart';
import '../data/desktop_access_repository.dart';
import 'desktop_login_page.dart';
import 'desktop_nfc_settings_page.dart';

/// One Windows application. The selector never grants or changes server roles.
class DesktopAccessGate extends StatefulWidget {
  const DesktopAccessGate({super.key});
  @override
  State<DesktopAccessGate> createState() => _DesktopAccessGateState();
}

class _DesktopAccessGateState extends State<DesktopAccessGate> {
  late final _access = DesktopAccessController(
    DesktopAccessRepository(Supabase.instance.client),
  );
  final _navigator = GlobalKey<NavigatorState>();
  NfcCard? _card;
  String? _cardUser;
  bool _externalBusy = false, _dismissedOffer = false;
  @override
  void initState() {
    super.initState();
    _access.addListener(_changed);
  }

  void _changed() {
    if (!mounted) return;
    final session = _access.session;
    if (session == null) {
      _cardUser = null;
      _card = null;
      _dismissedOffer = false;
    } else if (session.membership?.role == 'paciente' &&
        _cardUser != session.userId) {
      _cardUser = session.userId;
      _refreshCard(session.userId);
    }
    setState(() {});
  }

  Future<void> _refreshCard(String userId) async {
    try {
      final card = await SupabaseNfcAccountRepository(
        Supabase.instance.client,
      ).card();
      if (mounted && _access.session?.userId == userId)
        setState(() => _card = card);
    } catch (_) {
      /* An optional card lookup never blocks password access. */
    }
  }

  Future<void> _nfcSettings() async {
    final session = _access.session;
    await _navigator.currentState!.push<void>(
      MaterialPageRoute(
        builder: (_) => DesktopNfcSettingsPage(
          authenticated: session?.membership?.role == 'paciente',
        ),
      ),
    );
    if (mounted && session != null && _access.session?.userId == session.userId)
      await _refreshCard(session.userId);
  }

  Future<void> _nfcLogin(String email) async {
    if (_externalBusy ||
        _access.busy ||
        _access.audience != DesktopAudience.patient)
      return;
    setState(() => _externalBusy = true);
    try {
      final accepted = await _navigator.currentState!.push<bool>(
        MaterialPageRoute(builder: (_) => NfcRemoteLoginPage(email: email)),
      );
      if (mounted && accepted == true) await _access.acceptNfcSession();
    } finally {
      if (mounted) setState(() => _externalBusy = false);
    }
  }

  Future<void> _signOut() async {
    try {
      await _access.signOut();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo cerrar sesión. Intenta de nuevo.'),
          ),
        );
    }
  }

  void _passwordSettings() {
    final session = _access.session;
    if (session == null) return;
    _navigator.currentState!.push<void>(
      MaterialPageRoute(
        builder: (_) => PatientActivationPage(
          firstAccess: session.activationRequired,
          onSignOut: _signOut,
          onCompleted: (password) async {
            if (session.activationRequired) {
              await _access.signIn(session.email, password);
            } else if (mounted && _navigator.currentState!.canPop()) {
              _navigator.currentState!.pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Contraseña actualizada.')),
              );
            }
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _access.removeListener(_changed);
    _access.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = _access.session;
    final membership = session?.membership;
    final Widget page;
    if (session == null) {
      page = DesktopLoginPage(
        access: _access,
        externalBusy: _externalBusy,
        onNfc: _nfcLogin,
        onNfcSettings: _nfcSettings,
      );
    } else if (session.activationRequired) {
      page = PatientActivationNotice(
        onChangePassword: _passwordSettings,
        onSignOut: _signOut,
      );
    } else {
      page = switch (membership!.role) {
        'admin' => const PatientManagementPage(),
        'medico' => const MedicalRecordPage(),
        'enfermeria' => const MedicalRecordPage(isNurse: true),
        'paciente' => PatientHomePage(
          key: ValueKey('${session.userId}.${membership.organizationId}'),
          organizationId: membership.organizationId,
          onChangePassword: _passwordSettings,
          onNfcSettings: _nfcSettings,
          onLock: _access.lock,
          homeNotice: _card?.linked == false && !_dismissedOffer
              ? NfcLinkInvitation(
                  description:
                      'Vincula tu tarjeta desde CRIPH Pacientes en el celular para autorizar también el acceso en esta computadora.',
                  onLink: _nfcSettings,
                  onDismiss: () => setState(() => _dismissedOffer = true),
                )
              : null,
        ),
        _ => const Scaffold(
          body: Center(
            child: Text('No se encontró un panel para esta cuenta.'),
          ),
        ),
      };
    }
    return MobileSessionNavigator(
      navigatorKey: _navigator,
      sessionKey: session == null
          ? null
          : '${session.userId}.${session.activationRequired ? 'activation' : membership!.role}',
      child: page,
    );
  }
}
