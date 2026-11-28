import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:aprendiendo_flutter/features/auth/data/password_sign_in.dart';
import 'package:aprendiendo_flutter/features/nfc/data/nfc_account_repository.dart';
import 'package:aprendiendo_flutter/features/nfc/domain/nfc_models.dart';
import 'package:aprendiendo_flutter/features/mobile_access/data/mobile_identity_repository.dart';
import 'package:aprendiendo_flutter/features/mobile_access/domain/mobile_account.dart';

/// Entry policy only. Widgets, hardware reading and database calls live elsewhere.
class MobileAccessController extends ChangeNotifier {
  MobileAccessController({required this.identity, required this.nfc}) {
    _signedOut = identity.signedOut.listen(
      (_) => _clear(),
      // Retryable refresh failures also arrive on Supabase's auth event stream.
      onError: (Object _, StackTrace _) {},
    );
  }
  final MobileIdentityRepository identity;
  final NfcAccountRepository nfc;
  late final StreamSubscription<void> _signedOut;
  MobileAccount? account;
  NfcCard? card;
  bool busy = false, portalOpen = false;
  bool activationRequired = false;
  String? message, cardError;
  int _generation = 0;
  bool _disposed = false;
  bool _offerCardLink = false;

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  bool get needsEntryRecovery =>
      identity.hasSession && !portalOpen && (account == null || card == null);
  bool get canUseNfc =>
      identity.hasSession && account?.patientOnly == true && card != null;
  bool get canLinkCard => portalOpen && canUseNfc && card!.linked == false;
  bool get offerCardLink => canLinkCard && _offerCardLink;
  NfcScanPurpose get entryPurpose => canUseNfc && card!.linked
      ? NfcScanPurpose.unlock
      : NfcScanPurpose.readBeforeSignIn;

  void dismissCardOffer() {
    _offerCardLink = false;
    _emit();
  }

  Future<NfcScanPurpose?> prepareNfcEntry() async {
    if (busy || _disposed) return null;
    if (needsEntryRecovery) await initialize();
    if (_disposed || busy) return null;
    if (needsEntryRecovery) {
      message =
          cardError ??
          'No pudimos recuperar tu sesión. Revisa tu conexión y vuelve a pulsar NFC.';
      _emit();
      return null;
    }
    return entryPurpose;
  }

  Future<void> initialize() async {
    if (_disposed || busy || !needsEntryRecovery) return;
    final generation = ++_generation;
    busy = true;
    message = null;
    _emit();
    try {
      final current = await identity.account();
      if (_disposed || generation != _generation) return;
      if (!current.patientOnly || current.role != 'paciente') {
        await _wrongApplication(
          'Esta es CRIPH Pacientes. Utiliza CRIPH Profesional para tu cuenta de personal.',
          generation,
        );
        return;
      }
      account = current;
      await _loadCard(generation);
      // A restored session stays locked until an explicit entry.
    } catch (error) {
      if (error is MobileAccessFailure &&
          error.activationRequired &&
          !_disposed &&
          generation == _generation) {
        activationRequired = true;
        portalOpen = false;
        message = error.message;
      } else if (error is MobileAccessFailure && error.wrongApplication) {
        await _wrongApplication(error.message, generation);
      } else if (generation == _generation) {
        message = identity.hasSession
            ? 'No pudimos recuperar tu sesión. Revisa tu conexión y vuelve a pulsar NFC.'
            : 'Inicia sesión con correo y contraseña para volver a activar el acceso NFC.';
      }
    } finally {
      if (generation == _generation) {
        busy = false;
        _emit();
      }
    }
  }

  Future<bool> signIn(String email, String password) async {
    if (busy) return false;
    final generation = ++_generation;
    busy = true;
    message = null;
    _offerCardLink = false;
    activationRequired = false;
    account = null;
    card = null;
    portalOpen = false;
    _emit();
    try {
      await identity.signIn(email, password);
      final current = await identity.account();
      if (_disposed || generation != _generation) return false;
      if (!current.patientOnly || current.role != 'paciente') {
        await _wrongApplication(
          'Esta es CRIPH Pacientes. Utiliza CRIPH Profesional para tu cuenta de personal.',
          generation,
        );
        return false;
      }
      account = current;
      await _loadCard(generation);
      if (_disposed || generation != _generation) return false;
      portalOpen = true; // Password access is independent of NFC availability.
      _offerCardLink = card?.linked == false;
      return true;
    } catch (error) {
      if (error is MobileAccessFailure &&
          error.activationRequired &&
          !_disposed &&
          generation == _generation) {
        activationRequired = true;
        portalOpen = false;
        message = error.message;
      } else if (error is MobileAccessFailure && error.wrongApplication) {
        await _wrongApplication(error.message, generation);
      } else if (generation == _generation) {
        portalOpen = false;
        message = switch (error) {
          PasswordSignInException e => e.message,
          MobileAccessFailure e => e.message,
          _ =>
            'No se pudo iniciar sesión. Comprueba tu conexión y vuelve a intentarlo.',
        };
      }
      return false;
    } finally {
      if (generation == _generation) {
        busy = false;
        _emit();
      }
    }
  }

  Future<void> _wrongApplication(String reason, int generation) async {
    try {
      await identity.signOut();
    } catch (_) {}
    if (_disposed || _generation < generation || _generation > generation + 1) {
      return;
    }
    account = null;
    card = null;
    portalOpen = false;
    busy = false;
    message = reason;
    _emit();
  }

  Future<void> _loadCard(int generation) async {
    card = null;
    cardError = null;
    if (account?.patientOnly != true) return;
    try {
      final result = await nfc.card();
      if (!_disposed && generation == _generation) card = result;
    } catch (error) {
      if (generation == _generation) {
        cardError = error is NfcFailure
            ? error.message
            : 'No se pudo consultar tu tarjeta. Intenta de nuevo.';
      }
    }
  }

  Future<void> refreshCard() async {
    if (busy || account == null) return;
    final generation = _generation;
    busy = true;
    _emit();
    try {
      final current = await identity.account();
      if (_disposed || generation != _generation || current.id != account?.id) {
        return;
      }
      if (!current.patientOnly || current.role != 'paciente') {
        await _wrongApplication(
          'Utiliza CRIPH Profesional para tu cuenta de personal.',
          generation,
        );
        return;
      }
      account = current;
      await _loadCard(generation);
    } catch (error) {
      if (error is MobileAccessFailure &&
          error.activationRequired &&
          !_disposed &&
          generation == _generation) {
        activationRequired = true;
        portalOpen = false;
        message = error.message;
      } else if (error is MobileAccessFailure && error.wrongApplication) {
        await _wrongApplication(error.message, generation);
      } else if (generation == _generation) {
        card = null;
        cardError =
            'No se pudo comprobar el acceso. Inicia sesión con contraseña.';
      }
    } finally {
      if (generation == _generation) {
        busy = false;
        _emit();
      }
    }
  }

  Future<bool> unlockPatient(String expectedAccount) async {
    final generation = _generation;
    try {
      final current = await identity.account();
      if (_disposed ||
          generation != _generation ||
          current.id != expectedAccount ||
          account?.id != expectedAccount ||
          card?.linked != true ||
          !current.patientOnly ||
          current.role != 'paciente') {
        throw const MobileAccessFailure(
          'NFC es exclusivo para pacientes. Ingresa con contraseña.',
        );
      }
      account = current;
      portalOpen = true;
      _offerCardLink = false;
      message = null;
      _emit();
      return true;
    } catch (_) {
      if (generation == _generation) {
        portalOpen = false;
        message =
            'No se pudo verificar tu acceso. Revisa tu conexión o entra con contraseña.';
        _emit();
      }
      return false;
    }
  }

  void lock() {
    _offerCardLink = false;
    _generation++;
    busy = false;
    portalOpen = false;
    _emit();
  }

  Future<void> signOut() async {
    try {
      await identity.signOut();
      _clear();
    } catch (_) {
      message = 'No se pudo cerrar la sesión. Intenta de nuevo.';
      _emit();
    }
  }

  void _clear() {
    activationRequired = false;
    _offerCardLink = false;
    _generation++;
    account = null;
    card = null;
    cardError = null;
    portalOpen = false;
    busy = false;
    _emit();
  }

  @override
  void dispose() {
    _disposed = true;
    _signedOut.cancel();
    super.dispose();
  }
}
