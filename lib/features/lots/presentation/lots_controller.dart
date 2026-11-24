import '../../../core/domain/listing_failure.dart';
import '../domain/lot.dart';
import '../domain/lot_dispatch.dart';
import '../data/lot_dispatch_repository.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/lots_repository.dart';

enum LotsLoading { initial, refresh, search, more }

class LotsController extends ChangeNotifier {
  LotsController({
    required LotsRepository repository,
    required this.styleId,
    required this.styleNumber,
    this.pageSize = 10,
    this.initialStageOnly = false,
    LotDispatchRepository? dispatchRepository,
  }) : _repository = repository,
       _dispatchRepository = dispatchRepository;

  final LotsRepository _repository;
  final LotDispatchRepository? _dispatchRepository;
  final String styleId;
  final String styleNumber;
  final int pageSize;
  final bool initialStageOnly;
  final _dispatchedLotIds = <String>{};
  bool get initialLoading => loading == LotsLoading.initial;
  List<Lot> _lots = [];
  bool _trolleyLinked = false;
  bool get trolleyLinked => _trolleyLinked;
  List<Lot> get lots => List.unmodifiable(
    _lots.where(
      (lot) =>
          lot.linked == _trolleyLinked &&
          !_dispatchedLotIds.contains(lot.id) &&
          (!initialStageOnly ||
              (lot.status == 'READY' && lot.currentRouteSequence == 1)),
    ),
  );
  LotsLoading? loading = LotsLoading.initial;
  bool get busy => loading != null || dispatching;
  String? dispatchingLotId;
  bool get dispatching => dispatchingLotId != null;
  LotDispatchFailure? dispatchFailure;
  bool hasMore = false;
  String search = '';
  ListingFailure? error;
  ListingFailure? loadMoreError;
  int _nextPage = 0;
  int _version = 0;
  bool _disposed = false;
  Timer? _debounce;

  bool _current(int version) => !_disposed && version == _version;

  Future<LotDispatchReceipt?> dispatch(Lot lot) async {
    final repository = _dispatchRepository;
    if (_disposed || dispatching || !lot.canDispatch || repository == null) {
      return null;
    }
    final currentIndex = _lots.indexWhere((item) => item.id == lot.id);
    if (currentIndex < 0 || !_lots[currentIndex].canDispatch) return null;
    dispatchingLotId = lot.id;
    dispatchFailure = null;
    notifyListeners();
    try {
      final receipt = await repository.dispatch(lot.id);
      if (_disposed) return null;
      _dispatchedLotIds.add(lot.id);
      final index = _lots.indexWhere((item) => item.id == lot.id);
      if (index >= 0) _lots[index] = lot.dispatched();
      notifyListeners();
      // Reload after the write so an earlier in-flight page cannot restore READY.
      await refresh();
      return _disposed ? null : receipt;
    } on LotDispatchFailure catch (failure) {
      if (!_disposed) {
        dispatchFailure = failure;
        if (failure == LotDispatchFailure.notAllowed ||
            failure == LotDispatchFailure.trolleyRequired ||
            failure == LotDispatchFailure.unconfirmed) {
          await refresh();
        }
      }
      return null;
    } on Exception {
      if (!_disposed) dispatchFailure = LotDispatchFailure.request;
      return null;
    } finally {
      dispatchingLotId = null;
      if (!_disposed) notifyListeners();
    }
  }

  void setTrolleyLinked(bool value) {
    if (_disposed || value == _trolleyLinked) return;
    _trolleyLinked = value;
    notifyListeners();
  }

  Future<void> updateLinkedLot(Lot lot) async {
    if (_disposed) return;
    final index = _lots.indexWhere((item) => item.id == lot.id);
    if (index < 0) return;
    _lots[index] = lot;
    notifyListeners();
  }

  Future<void> refresh({bool searching = false}) async {
    if (_disposed) return;
    _debounce?.cancel();
    final version = ++_version;
    loading = searching
        ? LotsLoading.search
        : _lots.isEmpty
        ? LotsLoading.initial
        : LotsLoading.refresh;
    error = null;
    loadMoreError = null;
    notifyListeners();
    try {
      final batch = await _repository.fetchPage(
        styleId: styleId,
        page: 0,
        size: pageSize,
        search: search,
      );
      if (!_current(version)) return;
      _lots = List.of(batch.items);
      _nextPage = 1;
      hasMore = batch.items.isNotEmpty && _lots.length < batch.total;
    } on Exception {
      if (!_current(version)) return;
      error = ListingFailure.load;
    } finally {
      if (_current(version)) {
        loading = null;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    if (_disposed || busy || !hasMore) return;
    final version = ++_version;
    loading = LotsLoading.more;
    loadMoreError = null;
    notifyListeners();
    try {
      final batch = await _repository.fetchPage(
        styleId: styleId,
        page: _nextPage,
        size: pageSize,
        search: search,
      );
      if (!_current(version)) return;
      _lots.addAll(batch.items);
      _nextPage++;
      hasMore = batch.items.isNotEmpty && _lots.length < batch.total;
    } on Exception {
      if (!_current(version)) return;
      loadMoreError = ListingFailure.loadMore;
    } finally {
      if (_current(version)) {
        loading = null;
        notifyListeners();
      }
    }
  }

  void searchLots(String value) {
    final query = value.trim();
    if (_disposed || query == search) return;
    _debounce?.cancel();
    ++_version;
    search = query;
    _lots = [];
    hasMore = false;
    loading = LotsLoading.search;
    error = null;
    loadMoreError = null;
    notifyListeners();
    _debounce = Timer(
      const Duration(milliseconds: 350),
      () => unawaited(refresh(searching: true)),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    ++_version;
    _debounce?.cancel();
    super.dispose();
  }
}
