import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:aprendiendo_flutter/features/auth/data/password_sign_in.dart';
import 'package:aprendiendo_flutter/features/auth/domain/application_access_policy.dart';
import 'package:aprendiendo_flutter/features/staff_access/data/staff_auth_repository.dart';
import 'package:aprendiendo_flutter/features/staff_access/domain/staff_account.dart';

/// Staff portals open only after an explicit password login and role validation.
class StaffAccessController extends ChangeNotifier {
  StaffAccessController(this.repository) {
    _events = repository.signedOut.listen((_) => _clear());
  }
  final StaffAuthRepository repository;
  late final StreamSubscription<void> _events;
  StaffAccount? account;
  String? message;
  bool busy = false, _disposed = false;
  int _generation = 0;
  void _emit() {
    if (!_disposed) notifyListeners();
  }

  Future<bool> signIn(String email, String password) async {
    if (busy) return false;
    final generation = ++_generation;
    account = null;
    message = null;
    busy = true;
    _emit();
    try {
      final result = await repository.signIn(email, password);
      if (_disposed || generation != _generation) return false;
      if (!ApplicationAccessPolicy.staffRoles.contains(result.role)) {
        throw const ApplicationAccessDenied(
          'Esta cuenta no pertenece al personal. Utiliza CRIPH Pacientes.',
        );
      }
      account = result;
      return true;
    } on ApplicationAccessDenied catch (error) {
      try {
        await repository.signOut();
      } catch (_) {}
      if (!_disposed &&
          (_generation == generation || _generation == generation + 1)) {
        account = null;
        busy = false;
        message = error.message;
        _emit();
      }
      return false;
    } catch (error) {
      if (generation == _generation) {
        message = error is PasswordSignInException
            ? error.message
            : 'No se pudo iniciar sesión. Comprueba tu conexión y vuelve a intentarlo.';
      }
      return false;
    } finally {
      if (generation == _generation) {
        busy = false;
        _emit();
      }
    }
  }

  Future<void> signOut() async {
    try {
      await repository.signOut();
      _clear();
    } catch (_) {
      message = 'No se pudo cerrar sesión. Intenta de nuevo.';
      _emit();
    }
  }

  void _clear() {
    _generation++;
    account = null;
    busy = false;
    _emit();
  }

  @override
  void dispose() {
    _disposed = true;
    _events.cancel();
    super.dispose();
  }
}
