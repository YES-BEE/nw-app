import '../../../core/network/api_failure.dart';
import '../../nfc/domain/nfc_tag.dart';
import '../domain/lot.dart';
import '../domain/trolley_link_failure.dart';

typedef TrolleyLinkRequest =
    Future<Map<String, Object?>> Function(
      String path,
      String method,
      Map<String, Object?> body,
    );

class TrolleyLinkRepository {
  const TrolleyLinkRepository(this._request);
  final TrolleyLinkRequest _request;

  Future<Lot> link({required String lotId, required String uid}) async {
    try {
      final tag = NfcTag.fromJson(
        await _request('nfc/resolve', 'POST', {'uid': uid}),
      );
      if (!tag.isTrolley) {
        throw const TrolleyLinkFailure(TrolleyLinkFailureKind.wrongAsset);
      }
      if (!tag.matches(uid)) {
        throw const TrolleyLinkFailure(TrolleyLinkFailureKind.unknownTag);
      }
      final lot = Lot.fromJson(
        await _request('lots/${Uri.encodeComponent(lotId)}/trolley', 'PUT', {
          'trolleyId': tag.trolleyId,
        }),
      );
      if (lot.id != lotId || lot.trolleyId != tag.trolleyId) {
        throw const TrolleyLinkFailure(TrolleyLinkFailureKind.unconfirmed);
      }
      return lot;
    } on ApiFailure catch (error) {
      throw TrolleyLinkFailure(switch (error.code) {
        'UNKNOWN_NFC' => TrolleyLinkFailureKind.unknownTag,
        'NFC_NOT_ASSIGNED' => TrolleyLinkFailureKind.wrongAsset,
        'NFC_RETIRED' => TrolleyLinkFailureKind.inactiveTag,
        'TROLLEY_OCCUPIED' => TrolleyLinkFailureKind.occupied,
        'LOT_ALREADY_LINKED' => TrolleyLinkFailureKind.alreadyLinked,
        _ => switch (error.kind) {
          ApiFailureKind.access => TrolleyLinkFailureKind.access,
          ApiFailureKind.network => TrolleyLinkFailureKind.network,
          _ => TrolleyLinkFailureKind.request,
        },
      });
    } on TrolleyLinkFailure {
      rethrow;
    } on Exception {
      throw const TrolleyLinkFailure(TrolleyLinkFailureKind.request);
    }
  }
}
