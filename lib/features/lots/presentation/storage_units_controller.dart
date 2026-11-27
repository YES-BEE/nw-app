import 'package:flutter/foundation.dart';
import '../../../core/network/api_failure.dart';
import '../data/storage_units_repository.dart';
import '../domain/storage_unit.dart';

class StorageUnitsController extends ChangeNotifier {
  StorageUnitsController({
    required StorageUnitsRepository repository,
    required this.areaId,
    this.pageSize = 10,
  }) : _repository = repository;

  final StorageUnitsRepository _repository;
  final String areaId;
  final int pageSize;
  final _units = <StorageUnit>[];
  List<StorageUnit> get units => List.unmodifiable(_units);
  bool loading = false;
  bool failed = false;
  String? errorMessage;
  bool hasMore = true;
  int _page = 0;
  int _loaded = 0;
  bool _disposed = false;

  Future<void> load() async {
    if (_disposed || loading || !hasMore) return;
    loading = true;
    failed = false;
    errorMessage = null;
    notifyListeners();
    try {
      final batch = await _repository.fetchPage(
        areaId: areaId,
        page: _page,
        size: pageSize,
      );
      if (_disposed) return;
      _units.addAll(batch.items);
      _loaded += batch.loadedCount;
      _page++;
      hasMore = batch.loadedCount > 0 && _loaded < batch.total;
    } on ApiFailure catch (error) {
      if (!_disposed) {
        failed = true;
        errorMessage = error.message;
      }
    } on Exception {
      if (!_disposed) failed = true;
    } finally {
      if (!_disposed) {
        loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
