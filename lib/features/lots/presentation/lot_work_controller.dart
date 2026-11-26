import 'package:flutter/foundation.dart';
import '../../../core/network/api_failure.dart';
import '../data/lot_work_repository.dart';
import '../domain/process_execution.dart';

class LotWorkController extends ChangeNotifier {
  LotWorkController(
    this._repository,
    this.visitId, {
    List<ProcessExecution>? initialItems,
  }) {
    if (initialItems != null) {
      items = List.unmodifiable(initialItems);
      _allowedProcessIds = initialItems
          .map((item) => item.processId)
          .whereType<String>()
          .toSet();
    }
  }
  final LotWorkRepository _repository;
  final String visitId;
  List<ProcessExecution> items = const [];
  Set<String>? _allowedProcessIds;

  void replaceProcesses(List<ProcessExecution> processes) {
    if (_disposed || busy) return;
    items = List.unmodifiable(processes);
    _allowedProcessIds = processes
        .map((item) => item.processId)
        .whereType<String>()
        .toSet();
    failed = false;
    errorMessage = null;
    notifyListeners();
  }

  Future<List<ProcessExecution>> _processes() async {
    final rows = await _repository.processes(visitId);
    return rows
        .where(
          (item) =>
              _allowedProcessIds == null ||
              _allowedProcessIds!.contains(item.processId),
        )
        .toList();
  }

  bool busy = false;
  bool failed = false;
  String? errorMessage;
  bool _disposed = false;
  String? get currentProcessName {
    const priority = ['IN_PROGRESS', 'PAUSED', 'BLOCKED', 'PENDING'];
    for (final status in priority) {
      for (final process in items) {
        if (process.status == status && process.name.trim().isNotEmpty) {
          return process.name.trim();
        }
      }
    }
    return null;
  }

  Future<void> load() async {
    if (busy || _disposed) return;
    busy = true;
    failed = false;
    errorMessage = null;
    notifyListeners();
    try {
      items = await _processes();
    } on ApiFailure catch (error) {
      failed = true;
      errorMessage = error.message;
    } on Exception {
      failed = true;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<bool> perform(
    String id,
    String action,
    Map<String, Object?> body,
  ) async {
    if (busy || _disposed) return false;
    busy = true;
    failed = false;
    errorMessage = null;
    notifyListeners();
    try {
      await _repository.transition(id, action, body);
      if (_disposed) return true;
      items = await _processes();
      return true;
    } on ApiFailure catch (error) {
      failed = true;
      errorMessage = error.message;
      return false;
    } on Exception {
      failed = true;
      return false;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
