import '../../../core/data/json_fields.dart';

class Lot {
  const Lot({
    required this.id,
    this.number = '—',
    this.quantity,
    this.status = '',
    this.currentLocation = '',
    this.storageUnitCode,
    this.trolleyId,
    this.trolleyCode,
  });

  final String id;
  final String number;
  final int? quantity;
  final String status;
  final String currentLocation;
  final String? storageUnitCode;
  final String? trolleyId;
  final String? trolleyCode;
  bool get linked => trolleyId != null;
  bool get _canChangeTrolley =>
      const {'READY', 'AT_STATION', 'READY_FOR_DISPATCH'}.contains(status);
  bool get canLink => !linked && _canChangeTrolley;
  bool get canDelink => linked && _canChangeTrolley;

  factory Lot.fromJson(Map<String, Object?> json) => Lot(
    id: jsonId(json),
    number: jsonString(json, 'lot_number') ?? '—',
    quantity: jsonInt(json, 'quantity'),
    status: jsonString(json, 'status') ?? '',
    currentLocation: (jsonString(json, 'current_location_type') ?? '').trim(),
    storageUnitCode: jsonString(json, 'storage_unit_code')?.trim(),
    trolleyId: jsonString(json, 'trolley_id'),
    trolleyCode: jsonString(json, 'trolley_code')?.trim(),
  );
}
