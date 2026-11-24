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
  bool wasDispatched(String lotId) => _dispatched.contains(lotId);

  Future<LotDispatchReceipt?> dispatch(String lotId) async {
    if (_disposed || busy || wasDispatched(lotId)) return null;
    dispatchingLotId = lotId;
    failure = null;
    notifyListeners();
    try {
      final receipt = await _repository.dispatch(lotId);
      if (_disposed) return null;
      _dispatched.add(lotId);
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
