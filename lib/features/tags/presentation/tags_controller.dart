import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/network/api_failure.dart';
import '../data/tags_repository.dart';
import '../domain/managed_tag.dart';

class TagsController extends ChangeNotifier {
  TagsController(this.repository, {this.pageSize = 10});
  final TagsRepository repository;
  final int pageSize;
  List<ManagedTag> _tags = [];
  List<ManagedTag> get tags => List.unmodifiable(_tags);
  bool busy = false;
  bool loadingMore = false;
  bool hasMore = false;
  String search = '';
  String status = 'ACTIVE';
  ApiFailure? error;
  ApiFailure? moreError;
  int _nextPage = 0;
  int _version = 0;
  bool _disposed = false;
  Timer? _debounce;

  bool _current(int version) => !_disposed && version == _version;

  Future<void> refresh() => _load(false);
  Future<void> loadMore() async {
    if (busy || loadingMore || !hasMore || _debounce?.isActive == true) return;
    await _load(true);
  }

  Future<void> _load(bool more) async {
    if (_disposed) return;
    _debounce?.cancel();
    final version = ++_version;
    busy = !more;
    loadingMore = more;
    error = null;
    moreError = null;
    notifyListeners();
    try {
      final page = await repository.fetchPage(
        page: more ? _nextPage : 0,
        size: pageSize,
        search: search,
        status: status,
      );
      if (!_current(version)) return;
      _tags = more ? [..._tags, ...page.items] : List.of(page.items);
      _nextPage = more ? _nextPage + 1 : 1;
      hasMore = page.items.isNotEmpty && _tags.length < page.total;
    } on Exception catch (failure) {
      if (!_current(version)) return;
      final apiFailure = failure is ApiFailure
          ? failure
          : const ApiFailure(ApiFailureKind.invalidResponse);
      if (more) {
        moreError = apiFailure;
      } else {
        error = apiFailure;
      }
    } finally {
      if (_current(version)) {
        busy = false;
        loadingMore = false;
        notifyListeners();
      }
    }
  }

  void searchTags(String value) {
    if (_disposed || search == value.trim()) return;
    search = value.trim();
    ++_version;
    _tags = [];
    hasMore = false;
    busy = true;
    loadingMore = false;
    error = null;
    moreError = null;
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 350),
      () => unawaited(refresh()),
    );
    notifyListeners();
  }

  void setStatus(String value) {
    if (_disposed || status == value) return;
    status = value;
    _tags = [];
    unawaited(refresh());
  }

  @override
  void dispose() {
    _disposed = true;
    ++_version;
    _debounce?.cancel();
    super.dispose();
  }
}
