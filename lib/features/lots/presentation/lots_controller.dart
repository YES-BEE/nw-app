import '../../../core/domain/listing_failure.dart';
import '../domain/lot.dart';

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
  }) : _repository = repository;

  final LotsRepository _repository;
  final String styleId;
  final String styleNumber;
  final int pageSize;
  final bool initialStageOnly;
  bool get initialLoading => loading == LotsLoading.initial;
  List<Lot> _lots = [];
  bool _trolleyLinked = false;
  bool _showCancelled = false;
  bool get showCancelled => _showCancelled;
  bool get trolleyLinked => _trolleyLinked;
  List<Lot> get lots => List.unmodifiable(
    _lots.where(
      (lot) => _showCancelled
          ? lot.status == 'CANCELLED'
          : initialStageOnly
          ? lot.atPreparation &&
                lot.status == (_trolleyLinked ? 'DISPATCHED' : 'READY')
          : lot.linked == _trolleyLinked,
    ),
  );
  LotsLoading? loading = LotsLoading.initial;
  bool get busy => loading != null;
  bool hasMore = false;
  String search = '';
  ListingFailure? error;
  ListingFailure? loadMoreError;
  int _nextPage = 0;
  int _version = 0;
  bool _disposed = false;
  Timer? _debounce;

  bool _current(int version) => !_disposed && version == _version;

  Future<void> setTrolleyLinked(bool value) async {
    if (_disposed || (value == _trolleyLinked && !_showCancelled)) return;
    final wasCancelled = _showCancelled;
    _showCancelled = false;
    _trolleyLinked = value;
    if (initialStageOnly || wasCancelled) {
      _lots = [];
      hasMore = false;
      await refresh();
      return;
    }
    notifyListeners();
  }

  Future<void> setShowCancelled() async {
    if (_disposed || _showCancelled) return;
    _showCancelled = true;
    _lots = [];
    hasMore = false;
    await refresh();
  }

  Future<void> updateLinkedLot(Lot lot) async {
    if (_disposed) return;
    final index = _lots.indexWhere((item) => item.id == lot.id);
    if (index < 0) return;
    _lots[index] = lot;
    if (initialStageOnly &&
        lot.status != (_trolleyLinked ? 'DISPATCHED' : 'READY')) {
      await refresh();
      return;
    }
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
        status: _showCancelled
            ? 'CANCELLED'
            : initialStageOnly
            ? (_trolleyLinked ? 'DISPATCHED' : 'READY')
            : null,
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
        status: _showCancelled
            ? 'CANCELLED'
            : initialStageOnly
            ? (_trolleyLinked ? 'DISPATCHED' : 'READY')
            : null,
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
