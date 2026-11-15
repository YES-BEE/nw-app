import '../domain/auth_api.dart';
import '../domain/auth_models.dart';

/// Retains credentials only for this app run, including background/resume.
/// The old persistent store is cleared before accepting any session.
class RunSessionStore implements SessionStore {
  RunSessionStore({required SessionStore previousStore})
    : _previousStore = previousStore;

  final SessionStore _previousStore;
  Future<void>? _cleanup;
  StoredSession? _session;

  Future<void> get _ready => _cleanup ??= _previousStore.clear();

  @override
  Future<StoredSession?> read() async {
    await _ready;
    return _session;
  }

  @override
  Future<void> write(StoredSession session) async {
    await _ready;
    _session = session;
  }

  @override
  Future<void> clear() async {
    _session = null;
    await _ready;
  }
}
