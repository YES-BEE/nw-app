import 'package:nw_pad/features/nfc/domain/nfc_service.dart';

class UnsupportedNfcService implements NfcService {
  @override
  Future<NfcStatus> availability() async => NfcStatus.unsupported;

  @override
  Future<void> cancel() async {}

  @override
  Future<ScanResult> scan({required String readerMessage}) async =>
      throw StateError('Must not scan');
}
