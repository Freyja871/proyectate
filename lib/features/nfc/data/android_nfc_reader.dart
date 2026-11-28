import 'dart:async';
import 'package:flutter/services.dart';
import 'package:aprendiendo_flutter/features/nfc/domain/nfc_models.dart';

abstract interface class NfcReader {
  Future<NfcAvailability> status();
  Future<String> readOnce();
  Future<void> cancel();
  Future<void> openSettings();
}

/// Only transports tag identifiers. It has no database, account or session logic.
class AndroidNfcReader implements NfcReader {
  AndroidNfcReader() {
    _channel.setMethodCallHandler(_handle);
  }
  static const _channel = MethodChannel('criph/nfc');
  Completer<String>? _tag;
  int _scanId = 0;

  Future<void> _handle(MethodCall call) async {
    final data = call.arguments;
    if (call.method != 'tag' || data is! Map || data['scanId'] != _scanId) {
      return;
    }
    final uid = data['uid'];
    if (_tag?.isCompleted == false &&
        uid is String &&
        RegExp(r'^(?:[0-9A-F]{2}){2,20}$').hasMatch(uid)) {
      _tag!.complete(uid);
    }
  }

  @override
  Future<NfcAvailability> status() async {
    final result = await _channel.invokeMapMethod<String, dynamic>('status');
    return NfcAvailability(
      available: result?['available'] == true,
      enabled: result?['enabled'] == true,
    );
  }

  @override
  Future<String> readOnce() async {
    await cancel();
    final scanId = ++_scanId;
    final tag = Completer<String>();
    _tag = tag;
    try {
      final results = await Future.wait<Object?>([
        _channel.invokeMethod<void>('start', {'scanId': scanId}),
        tag.future.timeout(const Duration(seconds: 30)),
      ], eagerError: true);
      return results[1] as String;
    } on TimeoutException {
      throw const NfcFailure(
        'No se detectó la tarjeta. Acércala a la parte trasera del celular e intenta de nuevo.',
      );
    } on PlatformException catch (error) {
      throw NfcFailure(error.message ?? 'No se pudo iniciar el lector NFC.');
    } finally {
      if (scanId == _scanId) {
        _tag = null;
        await _channel.invokeMethod<void>('stop');
      }
    }
  }

  @override
  Future<void> cancel() async {
    _scanId++;
    final tag = _tag;
    _tag = null;
    if (tag != null && !tag.isCompleted) {
      tag.completeError(const NfcReadCancelled());
    }
    await _channel.invokeMethod<void>('stop');
  }

  @override
  Future<void> openSettings() => _channel.invokeMethod<void>('openSettings');
}
