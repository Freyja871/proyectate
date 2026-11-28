import 'package:flutter/foundation.dart';
import 'package:aprendiendo_flutter/features/nfc/data/android_nfc_reader.dart';
import 'package:aprendiendo_flutter/features/nfc/data/nfc_account_repository.dart';
import 'package:aprendiendo_flutter/features/nfc/domain/nfc_models.dart';

class NfcScanController extends ChangeNotifier {
  NfcScanController({
    required this.reader,
    required this.repository,
    required this.purpose,
    this.request,
  });
  final NfcReader reader;
  final NfcAccountRepository repository;
  final NfcScanPurpose purpose;
  final PcAccessRequest? request;
  bool busy = false, reading = false, success = false, readyToApprove = false;
  NfcAvailability? availability;
  String message = 'Acerca la tarjeta a la parte trasera del celular.';
  String? _uid;
  int _generation = 0;
  bool _disposed = false;
  void _emit() {
    if (!_disposed) notifyListeners();
  }

  Future<void> start() async {
    if (busy || success) return;
    final generation = ++_generation;
    _uid = null;
    readyToApprove = false;
    busy = true;
    _emit();
    try {
      if (request?.expired == true) {
        throw const NfcFailure(
          'La solicitud de la PC venció. Inicia otro intento.',
        );
      }
      availability = await reader.status();
      if (_disposed || generation != _generation) return;
      if (!availability!.available) {
        throw const NfcFailure(
          'Este celular no tiene lector NFC. Puedes entrar con contraseña.',
        );
      }
      if (!availability!.enabled) {
        throw const NfcFailure(
          'Activa NFC en los ajustes del celular y vuelve a intentar.',
        );
      }
      reading = true;
      message = 'Esperando tu tarjeta…';
      _emit();
      final uid = await reader.readOnce();
      if (_disposed || generation != _generation) return;
      if (purpose == NfcScanPurpose.readBeforeSignIn) {
        success = true;
        message =
            'Tarjeta leída. Identifica tu cuenta con correo y contraseña para continuar.';
        return;
      }
      reading = false;
      message = purpose == NfcScanPurpose.link
          ? 'Vinculando tu tarjeta…'
          : 'Verificando tu tarjeta…';
      _emit();
      if (purpose == NfcScanPurpose.link) {
        final card = await repository.link(uid);
        if (!card.linked) {
          throw const NfcFailure('El servidor no confirmó la vinculación.');
        }
      } else if (!await repository.verify(uid)) {
        throw const NfcFailure('Esta tarjeta no corresponde a tu cuenta.');
      }
      if (_disposed || generation != _generation) return;
      if (purpose == NfcScanPurpose.approvePc) {
        _uid = uid; // Only held in memory until approval/cancellation.
        readyToApprove = true;
        message =
            'Tarjeta reconocida. Comprueba el código antes de autorizar la PC.';
      } else {
        success = true;
        message = purpose == NfcScanPurpose.link
            ? 'Tu tarjeta quedó vinculada.'
            : 'Tarjeta reconocida.';
      }
    } on NfcReadCancelled {
      if (generation == _generation) {
        message = 'Lectura cancelada. Puedes intentarlo de nuevo.';
      }
    } catch (error) {
      if (generation == _generation) {
        message = error is NfcFailure
            ? error.message
            : 'No se pudo completar la lectura. Intenta de nuevo.';
      }
    } finally {
      if (generation == _generation) {
        busy = false;
        reading = false;
        _emit();
      }
    }
  }

  Future<void> approvePc() async {
    if (busy || !readyToApprove || _uid == null || request == null) return;
    final generation = _generation;
    busy = true;
    _emit();
    try {
      if (request!.expired) {
        throw const NfcFailure(
          'La solicitud venció. Vuelve a intentarlo desde la PC.',
        );
      }
      await repository.approvePc(request!.id, _uid!);
      if (_disposed || generation != _generation) return;
      success = true;
      message = 'Acceso autorizado. La PC abrirá tu portal.';
      _uid = null;
      readyToApprove = false;
    } catch (error) {
      if (generation == _generation) {
        message = error is NfcFailure
            ? error.message
            : 'No se pudo autorizar la PC. Intenta de nuevo.';
      }
    } finally {
      if (generation == _generation) {
        busy = false;
        _emit();
      }
    }
  }

  Future<void> cancel() async {
    _generation++;
    _uid = null;
    busy = false;
    reading = false;
    readyToApprove = false;
    message = 'Lectura pausada. Pulsa el círculo para volver a intentar.';
    await reader.cancel();
    _emit();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _uid = null;
    reader.cancel();
    super.dispose();
  }
}
