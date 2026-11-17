import '../../../core/data/json_fields.dart';

class NfcTag {
  const NfcTag({required this.uid, required this.assetType, this.trolleyId});
  final String uid;
  final String assetType;
  final String? trolleyId;
  bool get isTrolley => assetType == 'TROLLEY' && trolleyId != null;

  bool matches(String scannedUid) {
    String normalize(String value) =>
        value.replaceAll(RegExp(r'[\s:-]'), '').toUpperCase();
    return normalize(uid) == normalize(scannedUid);
  }

  factory NfcTag.fromJson(Map<String, Object?> json) => NfcTag(
    uid: jsonString(json, 'uid') ?? '',
    assetType: jsonString(json, 'asset_type') ?? '',
    trolleyId: jsonString(json, 'trolley_id'),
  );
}
