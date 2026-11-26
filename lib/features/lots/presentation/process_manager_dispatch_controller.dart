import 'package:flutter/foundation.dart';
import '../data/lot_dispatch_repository.dart';
import '../domain/lot_dispatch.dart';

class ProcessManagerDispatchController extends ChangeNotifier {
  ProcessManagerDispatchController(this._repository);
  final LotDispatchRepository _repository;
  final _dispatched = <String>{};
  String? dispatchingLotId;
  LotDispatchFailure? failure;
  bool _disposed = false;
  bool get busy => dispatchingLotId != null;
  bool wasDispatched(String lotId, {String? visitId}) =>
      _dispatched.contains('$lotId:${visitId ?? ''}');

  Future<LotDispatchReceipt?> dispatch(String lotId, {String? visitId}) async {
    if (_disposed || busy || wasDispatched(lotId, visitId: visitId)) {
      return null;
    }
    dispatchingLotId = lotId;
    failure = null;
    notifyListeners();
    try {
      final receipt = await _repository.dispatch(lotId);
      if (_disposed) return null;
      _dispatched.add('$lotId:${visitId ?? ''}');
      return receipt;
    } on LotDispatchFailure catch (error) {
      if (!_disposed) failure = error;
      return null;
    } on Exception {
      if (!_disposed) failure = LotDispatchFailure.unconfirmed;
      return null;
    } finally {
      dispatchingLotId = null;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
