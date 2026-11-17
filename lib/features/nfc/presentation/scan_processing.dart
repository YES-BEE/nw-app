import '../domain/nfc_service.dart';

typedef ScanResultProcessor = Future<String> Function(ScanResult result);

/// Presentation adapter for feature-specific, already localized feedback.
class ScanProcessingFailure implements Exception {
  const ScanProcessingFailure(this.message);
  final String message;
}
