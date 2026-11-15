import '../../../l10n/generated/app_localizations.dart';
import '../domain/nfc_service.dart';

extension LocalizedScanMessage on ScanMessage {
  String localize(AppLocalizations strings) => switch (this) {
    ScanMessage.availabilityFailed => strings.availabilityFailed,
    ScanMessage.succeeded => strings.scanSucceeded,
    ScanMessage.cancelled => strings.scanCancelled,
    ScanMessage.failed => strings.scanFailed,
    ScanMessage.alreadyScanning => strings.alreadyScanning,
    ScanMessage.unsupported => strings.nfcUnsupported,
    ScanMessage.timedOut => strings.scanTimedOut,
    ScanMessage.sessionEnded => strings.sessionEnded,
    ScanMessage.missingIdentifier => strings.missingIdentifier,
    ScanMessage.readFailed => strings.readFailed,
  };
}
