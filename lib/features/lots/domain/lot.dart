import '../../../core/data/json_fields.dart';

class Lot {
  const Lot({
    required this.id,
    this.number = '—',
    this.quantity,
    this.status = '',
    this.currentLocation = '',
    this.currentLocationName,
    this.trolleyId,
    this.trolleyCode,
    this.currentRouteSequence,
  });

  final String id;
  final String number;
  final int? quantity;
  final String status;
  final String currentLocation;
  final String? currentLocationName;
  final String? trolleyId;
  final String? trolleyCode;
  final int? currentRouteSequence;
  bool get linked => trolleyId != null;
  bool get _canChangeTrolley =>
      const {'READY', 'AT_STATION', 'READY_FOR_DISPATCH'}.contains(status);
  bool get canLink => !linked && _canChangeTrolley;
  bool get canDelink => linked && _canChangeTrolley;
  bool get canDispatch =>
      linked && status == 'READY' && currentRouteSequence == 1;

  Lot dispatched() => Lot(
    id: id,
    number: number,
    quantity: quantity,
    status: 'DISPATCHED',
    currentLocation: currentLocation,
    currentLocationName: currentLocationName,
    trolleyId: trolleyId,
    trolleyCode: trolleyCode,
    currentRouteSequence: currentRouteSequence,
  );

  Lot withLocationName(String? name) => Lot(
    id: id,
    number: number,
    quantity: quantity,
    status: status,
    currentLocation: currentLocation,
    currentLocationName: name,
    trolleyId: trolleyId,
    trolleyCode: trolleyCode,
    currentRouteSequence: currentRouteSequence,
  );

  factory Lot.fromJson(Map<String, Object?> json) => Lot(
    id: jsonId(json),
    number: jsonString(json, 'lot_number') ?? '—',
    quantity: jsonInt(json, 'quantity'),
    status: jsonString(json, 'status') ?? '',
    currentLocation: (jsonString(json, 'current_location_type') ?? '').trim(),
    currentLocationName:
        jsonString(json, 'current_location_name') ??
        jsonString(json, 'location_label') ??
        (json['current_location_type'] == 'TROLLEY'
            ? jsonString(json, 'trolley_code')
            : null),
    trolleyId: jsonString(json, 'trolley_id'),
    trolleyCode: jsonString(json, 'trolley_code')?.trim(),
    currentRouteSequence: jsonInt(json, 'current_route_sequence'),
  );
}
