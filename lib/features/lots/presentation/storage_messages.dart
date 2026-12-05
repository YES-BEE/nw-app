import '../../../core/network/api_failure.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/lot_receiving_repository.dart';
import '../domain/storage_failure.dart';

String storageFailureMessage(
  Object failure,
  AppLocalizations strings, {
  required String fallback,
}) => switch (failure) {
  ReceiptFailure.wrongTrolley => strings.receiveWrongTrolley,
  ReceiptFailure.wrongDestination => strings.receiveWrongDestination,
  StorageFailure.wrongUnit => strings.storageWrongUnit,
  StorageFailure.emptyUnit => strings.storageUnitEmpty,
  StorageFailure.wrongTrolley => strings.storageWrongTrolley,
  StorageFailure.occupiedTrolley => strings.trolleyOccupied,
  ApiFailure(code: 'STORAGE_UNIT_OCCUPIED') => strings.storageUnitOccupied,
  ApiFailure(code: 'STORAGE_UNIT_INACTIVE') => strings.storageUnitInactive,
  ApiFailure(code: 'STORAGE_OCCUPANCY_NOT_FOUND') => strings.storageLotChanged,
  ApiFailure(code: 'TROLLEY_OCCUPIED') => strings.trolleyOccupied,
  ApiFailure(code: 'TROLLEY_INACTIVE') => strings.storageTrolleyInactive,
  ApiFailure(code: 'NFC_RETIRED' || 'NFC_DISABLED' || 'NFC_NOT_ASSIGNED') =>
    strings.storageTagUnavailable,
  ApiFailure(kind: ApiFailureKind.access) => strings.receiveAccessDenied,
  _ => fallback,
};
