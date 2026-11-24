import 'dart:convert';
import '../../../core/data/json_fields.dart';

class AppNotification {
  const AppNotification({
    required this.id,
    this.lotStatus,
    this.trolleyId,
    this.locationType,
    this.locationName,
    this.locationId,
    this.createdAt,
    this.visitId,
    this.lotId,
    this.lotNumber,
    this.styleNumber,
    this.station,
  });

  final String id;
  final String? lotStatus;
  final String? trolleyId;
  final String? locationType;
  final String? locationName;
  final String? locationId;
  bool get working =>
      hasLotContext &&
      const {
        'AT_STATION',
        'IN_PROCESS',
        'IN_STORAGE',
        'AT_QC',
      }.contains(lotStatus);
  final DateTime? createdAt;
  final String? visitId;
  final String? lotId;
  final String? lotNumber;
  final String? styleNumber;
  final String? station;
  bool get incoming => lotStatus == 'DISPATCHED' && hasLotContext;
  bool get readyForDispatch =>
      lotStatus == 'READY_FOR_DISPATCH' && hasLotContext;
  bool get hasLotContext =>
      visitId != null &&
      visitId!.isNotEmpty &&
      lotId != null &&
      lotId!.isNotEmpty &&
      lotNumber != null &&
      lotNumber!.isNotEmpty &&
      station != null &&
      station!.isNotEmpty;

  AppNotification withLotStatus(
    String status, {
    String? trolleyId,
    String? locationType,
    String? locationName,
    String? locationId,
  }) => AppNotification(
    id: id,
    lotStatus: status,
    trolleyId: trolleyId,
    locationType: locationType,
    locationName: locationName,
    locationId: locationId,
    createdAt: createdAt,
    visitId: visitId,
    lotId: lotId,
    lotNumber: lotNumber,
    styleNumber: styleNumber,
    station: station,
  );

  factory AppNotification.fromJson(Map<String, Object?> row) {
    final raw = row['payload'];
    final encoded = raw is Map && raw['type'] == 'jsonb' ? raw['value'] : raw;
    final decoded = encoded is String ? jsonDecode(encoded) : encoded;
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Invalid notification payload');
    }
    String? field(String key) => jsonString(decoded, key);

    return AppNotification(
      id: jsonId(row),
      createdAt: DateTime.tryParse(jsonString(row, 'created_at') ?? ''),
      visitId: field('visitId'),
      lotId: field('lotId'),
      lotNumber: field('lotNumber'),
      styleNumber: field('styleNumber'),
      station: field('destinationStation'),
    );
  }
}
