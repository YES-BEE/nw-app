import '../../../core/data/json_fields.dart';

class LotDispatchReceipt {
  const LotDispatchReceipt({
    required this.lotId,
    required this.visitId,
    required this.stationId,
    required this.station,
  });
  final String lotId;
  final String visitId;
  final String stationId;
  final String station;

  factory LotDispatchReceipt.fromJson(Map<String, Object?> json) {
    String requiredField(String key) {
      final value = jsonString(json, key);
      if (value == null || value.isEmpty) throw FormatException('Missing $key');
      return value;
    }

    return LotDispatchReceipt(
      lotId: requiredField('lotId'),
      visitId: requiredField('visitId'),
      stationId: requiredField('destinationStationId'),
      station: requiredField('destinationStation'),
    );
  }
}

enum LotDispatchFailure implements Exception {
  trolleyRequired,
  notAllowed,
  access,
  unconfirmed,
  request,
}
