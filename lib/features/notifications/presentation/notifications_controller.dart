import 'package:flutter/foundation.dart';
import '../data/notifications_repository.dart';
import '../domain/app_notification.dart';

/// Paged notification feed for the Process Manager main lot listing.
class NotificationsController extends ChangeNotifier {
  NotificationsController(this._repository);
  final NotificationsRepository _repository;
  final _items = <String, AppNotification>{};
  List<AppNotification> get items => List.unmodifiable(_items.values);
  List<AppNotification> get itemsByLot {
    final seen = <String>{};
    return items
        .where(
          (item) => seen.add(
            item.lotId == null
                ? 'notification:${item.id}'
                : 'lot:${item.lotId}',
          ),
        )
        .toList(growable: false);
  }

  int total = 0;
  int revision = 0;
  bool loading = false;
  bool backgroundRefresh = false;
  bool refreshing = false;
  bool failed = false;
  bool hasMore = false;
  int _page = 0;
  int _loaded = 0;
  bool _disposed = false;
  bool _retryReset = false;
  String? _scopeFingerprint;

  Future<void> retry() => load(reset: _retryReset);

  Future<void> load({bool reset = false, bool background = false}) async {
    if (_disposed || loading) return;
    loading = true;
    refreshing = reset;
    _retryReset = reset;
    backgroundRefresh = background;
    failed = false;
    notifyListeners();
    try {
      final scope = await _repository.managerScope();
      if (_disposed) return;
      if (_scopeFingerprint != null && _scopeFingerprint != scope.fingerprint) {
        reset = true;
        refreshing = true;
        _retryReset = true;
        _items.clear();
        _page = 0;
        _loaded = 0;
        total = 0;
        notifyListeners();
      }
      final pages = reset && _page > 0 ? _page : 1;
      var nextPage = reset ? 0 : _page;
      var loaded = reset ? 0 : _loaded;
      var count = total;
      var more = false;
      final fetched = <AppNotification>[];
      for (var index = 0; index < pages; index++) {
        final batch = await _repository.fetchPage(nextPage, scope: scope);
        if (_disposed) return;
        fetched.addAll(batch.items);
        loaded += batch.loadedCount;
        nextPage++;
        count = batch.total;
        more = batch.loadedCount > 0 && loaded < count;
        if (!more) break;
      }
      if (reset) _items.clear();
      for (final item in fetched) {
        _items[item.id] = item;
      }
      total = count;
      hasMore = more;
      _loaded = loaded;
      _page = nextPage;
      revision++;
      _scopeFingerprint = scope.fingerprint;
    } on Exception {
      if (!_disposed) failed = true;
    } finally {
      loading = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
