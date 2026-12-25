import '../../../core/data/json_fields.dart';

class Lot {
  const Lot({
    required this.id,
    this.number = '—',
    this.quantity,
    this.quantityUnit,
    this.status = '',
    this.currentLocation,
    this.currentLocationName,
    this.storageUnitCode,
    this.trolleyId,
    this.trolleyCode,
    this.currentRouteSequence,
    this.initialPreparation,
    this.cancellationReason,
  });

  final String id;
  final String number;
  final num? quantity;
  final String? quantityUnit;
  final String status;
  final String? currentLocation;
  final String? currentLocationName;
  final String? storageUnitCode;
  final String? trolleyId;
  final String? trolleyCode;
  final int? currentRouteSequence;
  final bool? initialPreparation;
  final String? cancellationReason;
  bool get atPreparation => initialPreparation ?? currentRouteSequence == 1;
  bool get linked => trolleyId != null;
  bool get _canChangeTrolley =>
      const {'READY', 'AT_STATION', 'READY_FOR_DISPATCH'}.contains(status);
  bool get canLink => !linked && _canChangeTrolley;
  bool get canReassign => linked && status == 'DISPATCHED' && atPreparation;
  Lot withLocationName(String? name) => Lot(
    id: id,
    number: number,
    quantity: quantity,
    quantityUnit: quantityUnit,
    status: status,
    currentLocation: currentLocation,
    currentLocationName: name,
    storageUnitCode: storageUnitCode,
    trolleyId: trolleyId,
    trolleyCode: trolleyCode,
    currentRouteSequence: currentRouteSequence,
    initialPreparation: initialPreparation,
    cancellationReason: cancellationReason,
  );

  factory Lot.fromJson(Map<String, Object?> json) => Lot(
    id: jsonId(json),
    number: jsonRequiredString(json, 'lot_number'),
    quantity: jsonNumber(json, 'quantity'),
    quantityUnit: jsonQuantityUnit(json, 'quantity_unit'),
    status: jsonRequiredString(json, 'status'),
    currentLocation: jsonString(json, 'current_location_type'),
    storageUnitCode: jsonString(json, 'storage_unit_code'),
    trolleyId: jsonString(json, 'trolley_id'),
    trolleyCode: jsonString(json, 'trolley_code')?.trim(),
    currentRouteSequence: jsonInt(json, 'current_route_sequence'),
    initialPreparation: json['preparation_stage'] as bool?,
    cancellationReason: jsonString(json, 'cancellation_reason'),
  );
}
