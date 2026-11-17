import '../../../core/domain/listing_failure.dart';
import '../domain/production_style.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/styles_repository.dart';

enum StylesLoading { initial, refresh, search, more }

class StylesController extends ChangeNotifier {
  StylesController({
    required StylesRepository repository,
    required this.pageSize,
  }) : _repository = repository;

  final StylesRepository _repository;
  final int pageSize;
  List<ProductionStyle> _styles = [];
  List<ProductionStyle> get styles => List.unmodifiable(_styles);
  StylesLoading? loading = StylesLoading.initial;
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

  Future<void> refresh({bool searching = false}) async {
    if (_disposed) return;
    _debounce?.cancel();
    final version = ++_version;
    loading = searching
        ? StylesLoading.search
        : _styles.isEmpty
        ? StylesLoading.initial
        : StylesLoading.refresh;
    error = null;
    loadMoreError = null;
    notifyListeners();
    try {
      final batch = await _repository.fetchPage(
        page: 0,
        size: pageSize,
        search: search,
      );
      if (!_current(version)) return;
      _styles = List.of(batch.items);
      _nextPage = 1;
      hasMore = batch.items.isNotEmpty && _styles.length < batch.total;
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
    loading = StylesLoading.more;
    loadMoreError = null;
    notifyListeners();
    try {
      final batch = await _repository.fetchPage(
        page: _nextPage,
        size: pageSize,
        search: search,
      );
      if (!_current(version)) return;
      _styles.addAll(batch.items);
      _nextPage++;
      hasMore = batch.items.isNotEmpty && _styles.length < batch.total;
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

  void searchStyles(String value) {
    final query = value.trim();
    if (_disposed || query == search) return;
    _debounce?.cancel();
    ++_version;
    search = query;
    _styles = [];
    hasMore = false;
    loading = StylesLoading.search;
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
