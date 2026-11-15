enum NfcStatus { enabled, disabled, unsupported }

// Stable codes keep services/controllers independent of the display language.
enum ScanMessage {
  availabilityFailed,
  succeeded,
  cancelled,
  failed,
  alreadyScanning,
  unsupported,
  timedOut,
  sessionEnded,
  missingIdentifier,
  readFailed,
}

class ScanResult {
  const ScanResult({required this.identifier, required this.scannedAt});

  final String identifier;
  final DateTime scannedAt;
}

class ScanFailure implements Exception {
  const ScanFailure(this.code);

  final ScanMessage code;
}

class ScanCancelled implements Exception {
  const ScanCancelled();
}

abstract interface class NfcService {
  Future<NfcStatus> availability();
  Future<ScanResult> scan({required String readerMessage});
  Future<void> cancel();
}
