import '../../../core/network/api_failure.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../domain/lot_dispatch.dart';

class LotDispatchRepository {
  const LotDispatchRepository(this._client);
  final AuthenticatedApiClient _client;

  Future<LotDispatchReceipt> dispatch(String lotId) async {
    try {
      final response = await _client.request(
        'lots/${Uri.encodeComponent(lotId)}/dispatch',
        method: 'POST',
      );
      final receipt = LotDispatchReceipt.fromJson(response);
      if (receipt.lotId != lotId) {
        throw const FormatException('Unexpected dispatched lot');
      }
      return receipt;
    } on ApiFailure catch (error) {
      throw switch (error.code) {
        'TROLLEY_REQUIRED' => LotDispatchFailure.trolleyRequired,
        'INITIAL_DISPATCH_ONLY' => LotDispatchFailure.notAllowed,
        _ => switch (error.kind) {
          ApiFailureKind.access => LotDispatchFailure.access,
          ApiFailureKind.network => LotDispatchFailure.unconfirmed,
          _ => LotDispatchFailure.request,
        },
      };
    } on FormatException {
      throw LotDispatchFailure.unconfirmed;
    }
  }
}
