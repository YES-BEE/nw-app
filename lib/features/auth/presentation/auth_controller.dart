import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/auth_api.dart';
import '../domain/auth_models.dart';

enum AuthStage {
  restoring,
  signedOut,
  authenticated,
  changePassword,
  finishingPasswordChange,
}

class _Cancelled implements Exception {}

class AuthController extends ChangeNotifier {
  AuthController({required AuthApi api, required SessionStore store})
    : _api = api,
      _store = store;

  final AuthApi _api;
  final SessionStore _store;
  StoredSession? _session;
  AuthProfile? _profile;
  Timer? _expiryTimer;
  Future<void> _storageTail = Future<void>.value();
  int _epoch = 0;
  bool _disposed = false;
  bool _initialized = false;
  bool _loggingOut = false;
  bool _requestedPasswordChange = false;

  AuthStage stage = AuthStage.restoring;
  AuthFailure? failure;
  bool busy = false;
  bool get loggingOut => _loggingOut;

  String get displayName => _profile?.displayName.isNotEmpty == true
      ? _profile!.displayName
      : _profile?.username ?? '';
  bool get canCancelPasswordChange =>
      !busy &&
      _profile?.mustChangePassword == false &&
      _session?.passwordChangePending == false;
  bool get passwordChangeRequired =>
      _profile?.mustChangePassword == true ||
      _session?.passwordChangePending == true;

  bool get isStyleConfigurator => _profile?.role == 'STYLE_CONFIGURATOR';

  Future<Map<String, Object?>> lotRequest(
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    if (stage != AuthStage.authenticated || _api is! LotApi) {
      throw const AuthFailure(AuthFailureKind.access);
    }
    try {
      return await _authorized(
        (token) => (_api as LotApi).lotRequest(
          token,
          path,
          method: method,
          body: body,
        ),
        _epoch,
      );
    } on AuthFailure catch (error) {
      if (error.kind == AuthFailureKind.sessionExpired) await logout();
      rethrow;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _check(int epoch) {
    if (_disposed || epoch != _epoch) throw _Cancelled();
  }

  Future<void> _persist(StoredSession? session, int epoch) {
    final operation = _storageTail.then((_) async {
      _check(epoch);
      try {
        if (session == null) {
          await _store.clear();
        } else {
          await _store.write(session);
        }
      } on Exception {
        throw const AuthFailure(AuthFailureKind.storage);
      }
      _check(epoch);
    });
    _storageTail = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  Future<void> _forget(int epoch) async {
    _check(epoch);
    _session = null;
    _profile = null;
    _requestedPasswordChange = false;
    stage = AuthStage.signedOut;
    await _persist(null, epoch);
  }

  Future<void> _perform(
    Future<void> Function(int epoch) action, {
    bool clearOnError = false,
  }) async {
    if (busy || _disposed) return;
    final epoch = ++_epoch;
    _expiryTimer?.cancel();
    busy = true;
    failure = null;
    _notify();
    try {
      await action(epoch);
      _check(epoch);
    } on _Cancelled {
      // A newer operation or disposal owns the session now.
    } on Exception catch (error) {
      if (!_disposed && epoch == _epoch) {
        failure = error is AuthFailure
            ? error
            : const AuthFailure(AuthFailureKind.network);
        if (clearOnError || failure?.kind == AuthFailureKind.sessionExpired) {
          try {
            await _forget(epoch);
          } on AuthFailure catch (storageError) {
            failure = storageError;
          } on _Cancelled {
            // A newer operation is already signing out.
          }
        }
      }
    } finally {
      if (!_disposed && epoch == _epoch) {
        busy = false;
        _scheduleExpiry();
        _notify();
      }
    }
  }

  void _selectStage() {
    stage = _session!.passwordChangePending
        ? AuthStage.finishingPasswordChange
        : _profile!.mustChangePassword || _requestedPasswordChange
        ? AuthStage.changePassword
        : AuthStage.authenticated;
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    await _perform((epoch) async {
      try {
        final restored = await _store.read();
        _check(epoch);
        _session = restored;
      } on _Cancelled {
        rethrow;
      } on Exception {
        throw const AuthFailure(AuthFailureKind.storage);
      }
      _check(epoch);
      if (_session == null) {
        stage = AuthStage.signedOut;
        return;
      }
      final profile = await _authorized(_api.profile, epoch);
      _check(epoch);
      _profile = profile;
      if (_profile!.mustChangePassword && !_session!.passwordChangePending) {
        _session = StoredSession(access: _session!.access);
      } else if (!_session!.passwordChangePending &&
          _session!.refresh?.isValid != true) {
        final refresh = await _authorized(_api.issueRefreshToken, epoch);
        _check(epoch);
        _session = StoredSession(access: _session!.access, refresh: refresh);
      }
      await _persist(_session, epoch);
      _selectStage();
    }, clearOnError: true);
  }

  Future<void> signIn(String username, String password) =>
      _perform((epoch) async {
        await _forget(epoch);
        final access = await _api.login(username.trim(), password);
        _check(epoch);
        _session = StoredSession(access: access);
        final profile = await _authorized(_api.profile, epoch);
        _check(epoch);
        _profile = profile;
        if (!_profile!.mustChangePassword) {
          final refresh = await _authorized(_api.issueRefreshToken, epoch);
          _check(epoch);
          _session = StoredSession(access: _session!.access, refresh: refresh);
        }
        await _persist(_session, epoch);
        _selectStage();
      }, clearOnError: true);

  Future<void> _refreshAccess(int epoch) async {
    final current = _session;
    final refresh = current?.refresh;
    if (current == null || refresh == null || !refresh.isValid) {
      throw const AuthFailure(AuthFailureKind.sessionExpired);
    }
    AccessToken access;
    try {
      access = await _api.refresh(refresh.value);
    } on AuthFailure catch (error) {
      if (error.status == 401 || error.status == 403) {
        throw const AuthFailure(AuthFailureKind.sessionExpired);
      }
      rethrow;
    }
    _check(epoch);
    _session = StoredSession(
      access: access,
      refresh: current.refresh,
      passwordChangePending: current.passwordChangePending,
    );
    await _persist(_session, epoch);
  }

  Future<T> _authorized<T>(
    Future<T> Function(String token) request,
    int epoch, {
    bool currentPasswordRequest = false,
  }) async {
    _check(epoch);
    if (_session == null) {
      throw const AuthFailure(AuthFailureKind.sessionExpired);
    }
    if (!_session!.access.expiresAt.isAfter(DateTime.now().toUtc())) {
      await _refreshAccess(epoch);
    }
    _check(epoch);
    try {
      final response = await request(_session!.access.value);
      _check(epoch);
      return response;
    } on AuthFailure catch (error) {
      if (error.status != 401 ||
          (currentPasswordRequest && error.code == 'AUTHENTICATION_FAILED')) {
        rethrow;
      }
      await _refreshAccess(epoch);
      _check(epoch);
      try {
        final response = await request(_session!.access.value);
        _check(epoch);
        return response;
      } on AuthFailure catch (retryError) {
        if (retryError.status == 401) {
          throw const AuthFailure(AuthFailureKind.sessionExpired);
        }
        rethrow;
      }
    }
  }

  void openPasswordChange() {
    if (busy || stage != AuthStage.authenticated) return;
    _requestedPasswordChange = true;
    failure = null;
    stage = AuthStage.changePassword;
    _notify();
  }

  void cancelPasswordChange() {
    if (!canCancelPasswordChange) return;
    _requestedPasswordChange = false;
    failure = null;
    stage = AuthStage.authenticated;
    _notify();
  }

  Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) => _perform((epoch) async {
    if (_session == null || stage != AuthStage.changePassword) return;
    await _authorized(
      (token) => _api.changePassword(token, currentPassword, newPassword),
      epoch,
      currentPasswordRequest: true,
    );
    _check(epoch);
    // The backend revoked previous refresh tokens. Recovery must not repeat POST.
    _session = StoredSession(
      access: _session!.access,
      passwordChangePending: true,
    );
    stage = AuthStage.finishingPasswordChange;
    _notify();
    try {
      await _persist(_session, epoch);
    } on AuthFailure {
      // Remove any previously saved refresh token if saving recovery state fails.
      await _persist(null, epoch);
      rethrow;
    }
    await _completePasswordChange(epoch);
  });

  Future<void> finishPasswordChange() => _perform((epoch) async {
    if (_session?.passwordChangePending != true) return;
    await _completePasswordChange(epoch);
  });

  Future<void> _completePasswordChange(int epoch) async {
    if (_session!.refresh?.isValid != true) {
      final refresh = await _authorized(_api.issueRefreshToken, epoch);
      _check(epoch);
      _session = StoredSession(
        access: _session!.access,
        refresh: refresh,
        passwordChangePending: true,
      );
      await _persist(_session, epoch);
    }
    final profile = await _authorized(_api.profile, epoch);
    _check(epoch);
    if (profile.mustChangePassword) {
      throw const AuthFailure(AuthFailureKind.invalidResponse);
    }
    final completed = StoredSession(
      access: _session!.access,
      refresh: _session!.refresh,
    );
    await _persist(completed, epoch);
    _check(epoch);
    _session = completed;
    _profile = profile;
    _requestedPasswordChange = false;
    _selectStage();
  }

  Future<void> logout() async {
    if (_loggingOut || _disposed) return;
    _loggingOut = true;
    final previous = _session;
    final epoch = ++_epoch;
    _expiryTimer?.cancel();
    _session = null;
    _profile = null;
    _requestedPasswordChange = false;
    stage = AuthStage.signedOut;
    busy = true;
    failure = null;
    _notify();
    try {
      await _persist(null, epoch);
    } on AuthFailure catch (error) {
      if (!_disposed && epoch == _epoch) failure = error;
    } on _Cancelled {
      // Disposal already removed the protected screen.
    }
    try {
      if (previous?.refresh case final refresh?) {
        await _api.logout(previous!.access.value, refresh.value);
      }
    } on Exception {
      // Local sign-out remains effective if server revocation is unavailable.
    } finally {
      _loggingOut = false;
      if (!_disposed && epoch == _epoch) {
        busy = false;
        _notify();
      }
    }
  }

  void clearFailure() {
    if (failure == null || busy) return;
    failure = null;
    _notify();
  }

  void _scheduleExpiry() {
    _expiryTimer?.cancel();
    final session = _session;
    if (session == null) return;
    final remaining = session.access.expiresAt.difference(
      DateTime.now().toUtc(),
    );
    _expiryTimer = Timer(
      remaining.isNegative ? Duration.zero : remaining,
      () => unawaited(_renewSession()),
    );
  }

  Future<void> _renewSession() => _perform((epoch) async {
    await _refreshAccess(epoch);
    final profile = await _authorized(_api.profile, epoch);
    _check(epoch);
    _profile = profile;
    if (profile.mustChangePassword && !_session!.passwordChangePending) {
      _session = StoredSession(access: _session!.access);
      await _persist(_session, epoch);
    }
    _selectStage();
  }, clearOnError: true);

  void resume() {
    if (!busy &&
        _session != null &&
        !_session!.access.expiresAt.isAfter(DateTime.now().toUtc())) {
      unawaited(_renewSession());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _epoch++;
    _expiryTimer?.cancel();
    _api.close();
    super.dispose();
  }
}
