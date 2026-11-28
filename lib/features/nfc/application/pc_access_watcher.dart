import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:aprendiendo_flutter/features/nfc/data/nfc_account_repository.dart';
import 'package:aprendiendo_flutter/features/nfc/domain/nfc_models.dart';

/// Polling is active only while the app is visible and the account is eligible.
class PcAccessWatcher extends ChangeNotifier {
  PcAccessWatcher(this.repository);
  final NfcAccountRepository repository;
  PcAccessRequest? request;
  Timer? _timer;
  bool _polling = false, _disposed = false;
  int _generation = 0;
  final Set<String> _handled = {};

  void start() {
    if (_timer != null) return;
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => poll());
    unawaited(poll());
  }

  void stop() {
    _generation++;
    _timer?.cancel();
    _timer = null;
    if (request != null) {
      request = null;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> poll() async {
    if (_polling || _timer == null) return;
    final generation = _generation;
    _polling = true;
    try {
      var next = await repository.pendingPc();
      if (_disposed || generation != _generation) return;
      if (next?.expired == true || _handled.contains(next?.id)) next = null;
      if (next?.id != request?.id) {
        request = next;
        notifyListeners();
      }
    } catch (_) {
      // A transient network failure must not invent a request or remove a card.
      if (request?.expired == true) {
        request = null;
        if (!_disposed) notifyListeners();
      }
    } finally {
      _polling = false;
    }
  }

  void handled(String id) {
    _handled.add(id);
    if (_handled.length > 100) _handled.remove(_handled.first);
    if (request?.id == id) request = null;
  }

  @override
  void dispose() {
    _disposed = true;
    stop();
    super.dispose();
  }
}
