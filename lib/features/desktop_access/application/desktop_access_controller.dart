import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../auth/data/password_sign_in.dart';
import '../../auth/domain/application_access_policy.dart';
import '../data/desktop_access_repository.dart';

class DesktopAccessController extends ChangeNotifier {
  DesktopAccessController(this.repository) {
    _signedOut = repository.signedOut.listen((_) {
      session = null;
      _notify();
    });
  }
  final DesktopAccessRepository repository;
  late final StreamSubscription<void> _signedOut;
  DesktopAudience audience = DesktopAudience.patient;
  DesktopSession? session;
  bool busy = false, _disposed = false;
  String? error;
  PasswordSignInException? diagnostic;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void select(DesktopAudience value) {
    if (busy || session != null) return;
    audience = value;
    error = null;
    diagnostic = null;
    _notify();
  }

  Future<void> signIn(
    String email,
    String password, {
    bool windowsPrompt = false,
  }) => _authenticate(() async {
    await repository.signIn(email, password, windowsPrompt: windowsPrompt);
    return repository.resolve(audience);
  });
  Future<void> acceptNfcSession() =>
      _authenticate(() => repository.resolve(DesktopAudience.patient));

  Future<void> _authenticate(Future<DesktopSession> Function() action) async {
    if (busy) return;
    busy = true;
    error = null;
    diagnostic = null;
    _notify();
    try {
      final result = await action();
      if (!_disposed) session = result;
    } on PasswordSignInCancelled {
      // Closing the Windows credentials dialog is not an invalid password.
    } catch (failure) {
      // Rejected audiences never retain access to an authenticated portal.
      try {
        await repository.signOut();
      } catch (_) {}
      if (!_disposed) {
        session = null;
        if (failure is PasswordSignInException) {
          error = failure.message;
          diagnostic = failure;
        } else if (failure is ApplicationAccessDenied) {
          error = failure.message;
        } else {
          error =
              'No se pudo comprobar el acceso. Revisa la conexión e intenta de nuevo.';
        }
      }
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> signOut() async {
    await repository.signOut();
    session = null;
    _notify();
  }

  void lock() {
    session = null;
    error = null;
    diagnostic = null;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_signedOut.cancel());
    super.dispose();
  }
}
