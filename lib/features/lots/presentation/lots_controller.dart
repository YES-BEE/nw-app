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
  }) : _repository = repository;

  final LotsRepository _repository;
  final String styleId;
  final String styleNumber;
  final int pageSize;
  bool get initialLoading => loading == LotsLoading.initial;
  List<Map<String, Object?>> _lots = [];
  List<Map<String, Object?>> get lots => List.unmodifiable(_lots);
  LotsLoading? loading = LotsLoading.initial;
  bool get busy => loading != null;
  bool hasMore = false;
  String search = '';
  String? error;
  String? loadMoreError;
  int _nextPage = 0;
  int _version = 0;
  bool _disposed = false;
  Timer? _debounce;

  bool _current(int version) => !_disposed && version == _version;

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
      _lots = batch.items;
      _nextPage = 1;
      hasMore = batch.items.isNotEmpty && _lots.length < batch.total;
    } on Exception {
      if (!_current(version)) return;
      error = 'Unable to load lots. Please retry.';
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
      loadMoreError = 'Unable to load more lots. Please retry.';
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
