import 'mobile_session_navigator.dart';
import 'package:aprendiendo_flutter/features/nfc/presentation/nfc_replacement_page.dart';
import 'package:aprendiendo_flutter/features/patient_activation/presentation/patient_activation_page.dart';
import 'package:aprendiendo_flutter/features/patient_activation/presentation/patient_activation_notice.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:aprendiendo_flutter/features/nfc/application/pc_access_watcher.dart';
import 'package:aprendiendo_flutter/features/nfc/data/android_nfc_reader.dart';
import 'package:aprendiendo_flutter/features/nfc/data/nfc_account_repository.dart';
import 'package:aprendiendo_flutter/features/nfc/domain/nfc_models.dart';
import 'package:aprendiendo_flutter/features/nfc/presentation/nfc_account_page.dart';
import 'package:aprendiendo_flutter/features/nfc/presentation/nfc_scan_page.dart';
import 'package:aprendiendo_flutter/features/mobile_access/application/mobile_access_controller.dart';
import 'package:aprendiendo_flutter/features/mobile_access/data/mobile_identity_repository.dart';
import 'package:aprendiendo_flutter/features/mobile_access/presentation/mobile_login_page.dart';
import 'package:aprendiendo_flutter/features/mobile_access/presentation/mobile_portal.dart';
import 'package:aprendiendo_flutter/features/mobile_access/presentation/nfc_link_invitation.dart';

/// Owns navigation/lifecycle; the controller owns access, repositories own I/O.
class MobileAccessGate extends StatefulWidget {
  const MobileAccessGate({super.key});
  @override
  State<MobileAccessGate> createState() => _MobileAccessGateState();
}

class _MobileAccessGateState extends State<MobileAccessGate>
    with WidgetsBindingObserver {
  late final _repository = SupabaseNfcAccountRepository(
    Supabase.instance.client,
  );
  late final _access = MobileAccessController(
    identity: SupabaseMobileIdentityRepository(Supabase.instance.client),
    nfc: _repository,
  );
  late final _watcher = PcAccessWatcher(_repository);
  final NfcReader _reader = AndroidNfcReader();
  final _navigator = GlobalKey<NavigatorState>();
  bool _foreground = true, _scanOpen = false, _pcScheduled = false;
  NfcAvailability? _availability;
  bool _showPassword = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _access.addListener(_accessChanged);
    _watcher.addListener(_pcChanged);
    _initialize();
  }

  Future<void> _initialize() async {
    final accessReady = _access.initialize();
    try {
      _availability = await _reader.status();
    } catch (_) {
      /* Password remains available. */
    }
    if (!mounted) return;
    await accessReady;
    if (mounted) _accessChanged();
  }

  void _accessChanged() {
    if (!mounted) return;
    setState(() {
      if (_access.portalOpen) _showPassword = false;
    });
    final canWatch =
        _foreground &&
        _access.account?.patientOnly == true &&
        _access.card?.linked == true &&
        _availability?.available == true;
    if (canWatch) {
      _watcher.start();
      _pcChanged();
    } else {
      _watcher.stop();
    }
  }

  void _pcChanged() {
    if (!mounted ||
        !_foreground ||
        _scanOpen ||
        _access.busy ||
        _pcScheduled ||
        _watcher.request == null) {
      return;
    }
    _pcScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _pcScheduled = false;
      final request = _watcher.request;
      if (!mounted ||
          !_foreground ||
          _scanOpen ||
          _access.busy ||
          request == null) {
        return;
      }
      await _openScan(NfcScanPurpose.approvePc, request: request);
    });
  }

  Future<void> _openEntryScan() async {
    if (_scanOpen || !_foreground) return;
    final purpose = await _access.prepareNfcEntry();
    if (!mounted || purpose == null) return;
    await _openScan(purpose);
  }

  Future<bool> _openScan(
    NfcScanPurpose purpose, {
    PcAccessRequest? request,
  }) async {
    final account = _access.account;
    final allowed = switch (purpose) {
      NfcScanPurpose.readBeforeSignIn => !_access.portalOpen,
      NfcScanPurpose.link => _access.canLinkCard,
      NfcScanPurpose.unlock ||
      NfcScanPurpose.approvePc => _access.canUseNfc && _access.card!.linked,
    };
    if (_scanOpen || !_foreground || _access.busy || !allowed) return false;
    final fromEntry = !_access.portalOpen && request == null;
    FocusManager.instance.primaryFocus?.unfocus();
    _scanOpen = true;
    var success = false;
    try {
      success =
          await _navigator.currentState!.push<bool>(
            MaterialPageRoute(
              builder: (_) => NfcScanPage(
                reader: _reader,
                repository: _repository,
                purpose: purpose,
                request: request,
                watcher: request == null ? null : _watcher,
                onUsePassword: fromEntry ? () => _setShowPassword(true) : null,
              ),
            ),
          ) ==
          true;
      if (!mounted ||
          purpose == NfcScanPurpose.readBeforeSignIn ||
          _access.account?.id != account?.id) {
        return false;
      }
      if (request != null) {
        _watcher.handled(request.id);
        if (!success) {
          try {
            await _repository.rejectPc(request.id);
          } catch (_) {}
        }
      } else if (purpose == NfcScanPurpose.link) {
        await _access.refreshCard();
      } else if (success && _foreground) {
        success = await _access.unlockPatient(account!.id);
      }
    } finally {
      _scanOpen = false;
      if (mounted) _pcChanged();
    }
    return success;
  }

  void _passwordSettings() {
    final firstAccess = _access.activationRequired;
    _navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => PatientActivationPage(
          firstAccess: firstAccess,
          onSignOut: _access.signOut,
          onCompleted: (password) async {
            if (firstAccess) {
              final email = Supabase.instance.client.auth.currentUser!.email!;
              await _access.signIn(email, password);
            } else if (_navigator.currentState!.canPop()) {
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

  void _setShowPassword(bool visible) {
    if (mounted) setState(() => _showPassword = visible);
  }

  Future<void> _replaceCard() async {
    await _navigator.currentState!.push<bool>(
      MaterialPageRoute(builder: (_) => NfcReplacementPage(reader: _reader)),
    );
    await _access.refreshCard();
  }

  void _cardSettings() {
    _navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => NfcAccountPage(
          access: _access,
          onScan: _openScan,
          onReplace: _replaceCard,
        ),
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (_foreground == foreground) return;
    _foreground = foreground;
    if (!_foreground) {
      _watcher.stop();
      unawaited(_reader.cancel());
      _access.lock();
    } else {
      if (_access.needsEntryRecovery) unawaited(_access.initialize());
      _accessChanged();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _access.removeListener(_accessChanged);
    _watcher.removeListener(_pcChanged);
    _watcher.dispose();
    _access.dispose();
    unawaited(_reader.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final account = _access.account;
    final open = _access.portalOpen && account != null;
    final page = _access.activationRequired
        ? PatientActivationNotice(
            onChangePassword: _passwordSettings,
            onSignOut: () => _access.signOut(),
          )
        : open
        ? MobilePortal(
            account: account,
            onSignOut: _access.signOut,
            onChangePassword: _passwordSettings,
            onLock: _access.lock,
            homeNotice:
                _access.offerCardLink && _availability?.available == true
                ? NfcLinkInvitation(
                    onLink: _access.busy
                        ? null
                        : () => _openScan(NfcScanPurpose.link),
                    onDismiss: _access.dismissCardOffer,
                  )
                : null,
            onNfcSettings: _availability?.available == true
                ? _cardSettings
                : null,
          )
        : MobileLoginPage(
            access: _access,
            onNfc: _openEntryScan,
            showPassword: _showPassword,
            onShowPassword: _setShowPassword,
          );
    // Removing the portal page also removes its pushed detail/dialog routes.
    return MobileSessionNavigator(
      navigatorKey: _navigator,
      sessionKey: _access.activationRequired
          ? 'activation'
          : open
          ? account.id
          : null,
      child: page,
    );
  }
}
