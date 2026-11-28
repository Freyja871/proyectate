enum NfcScanPurpose { readBeforeSignIn, link, unlock, approvePc }

class NfcCard {
  const NfcCard({required this.linked, this.lastDigits = ''});
  final bool linked;
  final String lastDigits;
}

class PcAccessRequest {
  const PcAccessRequest({
    required this.id,
    required this.code,
    required this.expiresAt,
  });
  final String id, code;
  final DateTime expiresAt;
  bool get expired => !expiresAt.isAfter(DateTime.now().toUtc());
}

class NfcAvailability {
  const NfcAvailability({required this.available, required this.enabled});
  final bool available, enabled;
}

class NfcFailure implements Exception {
  const NfcFailure(this.message, {this.accessDenied = false});
  final String message;
  final bool accessDenied;
}

class NfcReadCancelled implements Exception {
  const NfcReadCancelled();
}
