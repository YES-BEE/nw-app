import '../../../core/network/authenticated_api_client.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/auth_api.dart';
import '../domain/auth_models.dart';
import '../domain/credential_policy.dart';

enum AuthStage {
  restoring,
  signedOut,
  authenticated,
  changePassword,
  finishingPasswordChange,
}

class _Cancelled implements Exception {}

class AuthController extends ChangeNotifier implements RequestAuthorizer {
  AuthController({required AuthApi api, required SessionStore store})
    : _api = api,
      _store = store;

  final AuthApi _api;
  final SessionStore _store;
  StoredSession? _session;
  AuthProfile? _profile;
  CredentialPolicy? _credentialPolicy;
  CredentialPolicy? get credentialPolicy => _credentialPolicy;
  Timer? _expiryTimer;
  Future<void> _storageTail = Future<void>.value();
  int _epoch = 0;
  bool _disposed = false;
  bool _initialized = false;
  bool _loggingOut = false;
  Future<void>? _profileRefresh;
  int _workspaceRevision = 0;
  int get workspaceRevision => _workspaceRevision;

  AuthStage stage = AuthStage.restoring;
  ApiFailure? failure;
  bool busy = false;
  bool get loggingOut => _loggingOut;

  String get username => _profile?.username ?? '';

  String get displayName => _profile?.displayName.isNotEmpty == true
      ? _profile!.displayName
      : _profile?.username ?? '';

  bool get isStyleConfigurator =>
      _profile?.effectivePadWorkflow == 'PREPARATION_DISPATCH';
  bool get isProcessManager =>
      _profile?.effectivePadWorkflow == 'PROCESS_EXECUTION';
  bool hasModule(String key) => _profile?.hasModule(key) ?? false;
  bool get canManageTags =>
      stage == AuthStage.authenticated &&
      isStyleConfigurator &&
      hasModule('tags');

  @override
  Future<T> authorize<T>(Future<T> Function(String token) operation) async {
    if (stage != AuthStage.authenticated) {
      throw const ApiFailure(ApiFailureKind.access);
    }
    final epoch = _epoch;
    try {
      return await _authorized(operation, epoch);
    } on ApiFailure catch (error) {
      _check(epoch);
      if (error.sessionRevoked || error.kind == ApiFailureKind.sessionExpired) {
        await logout(reason: error);
      } else if (error.status == 403) {
        // Reload permissions, but never replay a rejected operation or treat
        // an ordinary resource denial as an account deactivation.
        await refreshProfile();
      }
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
        throw const ApiFailure(ApiFailureKind.storage);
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
    stage = AuthStage.signedOut;
    await _persist(null, epoch);
  }

  Future<void> _perform(
    Future<void> Function(int epoch) action, {
    bool clearOnError = false,
    bool preserveFailure = false,
  }) async {
    if (busy || _disposed) return;
    final epoch = ++_epoch;
    _expiryTimer?.cancel();
    busy = true;
    if (!preserveFailure) failure = null;
    _notify();
    try {
      await action(epoch);
      _check(epoch);
    } on _Cancelled {
      // A newer operation or disposal owns the session now.
    } on Exception catch (error) {
      if (!_disposed && epoch == _epoch) {
        failure = error is ApiFailure
            ? error
            : const ApiFailure(ApiFailureKind.network);
        if (clearOnError ||
            failure?.sessionRevoked == true ||
            failure?.kind == ApiFailureKind.sessionExpired) {
          try {
            await _forget(epoch);
          } on ApiFailure catch (storageError) {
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

  void _applyProfile(AuthProfile profile) {
    final old = _profile;
    if (old == null ||
        old.role != profile.role ||
        old.effectivePadWorkflow != profile.effectivePadWorkflow ||
        !setEquals(old.moduleKeys, profile.moduleKeys) ||
        !setEquals(old.processScope, profile.processScope)) {
      _workspaceRevision++;
    }
    _profile = profile;
  }

  void _selectStage() {
    stage = _session!.passwordChangePending
        ? AuthStage.finishingPasswordChange
        : _profile!.mustChangePassword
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
        throw const ApiFailure(ApiFailureKind.storage);
      }
      _check(epoch);
      if (_session == null) {
        stage = AuthStage.signedOut;
        await _loadCredentialPolicy(epoch);
        return;
      }
      final profile = await _authorized(_api.profile, epoch);
      _check(epoch);
      _applyProfile(profile);
      if (_profile!.mustChangePassword && !_session!.passwordChangePending) {
        _session = StoredSession(access: _session!.access);
      } else if (!_session!.passwordChangePending &&
          _session!.refresh?.isValid != true) {
        final refresh = await _authorized(_api.issueRefreshToken, epoch);
        _check(epoch);
        _session = StoredSession(access: _session!.access, refresh: refresh);
      }
      await _persist(_session, epoch);
      if (_profile!.mustChangePassword && !_session!.passwordChangePending) {
        await _loadCredentialPolicy(epoch);
      }
      _selectStage();
    }, clearOnError: true);
  }

  Future<void> signIn(String username, String password) =>
      _perform((epoch) async {
        await _forget(epoch);
        if (_credentialPolicy == null) await _loadCredentialPolicy(epoch);
        final access = await _api.login(username.trim(), password);
        _check(epoch);
        _session = StoredSession(access: access);
        final profile = await _authorized(_api.profile, epoch);
        _check(epoch);
        _applyProfile(profile);
        if (profile.mustChangePassword) await _loadCredentialPolicy(epoch);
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
      throw const ApiFailure(ApiFailureKind.sessionExpired);
    }
    AccessToken access;
    try {
      access = await _api.refresh(refresh.value);
    } on ApiFailure catch (error) {
      if (error.sessionRevoked) rethrow;
      if (error.status == 401 || error.status == 403) {
        throw const ApiFailure(ApiFailureKind.sessionExpired);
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
      throw const ApiFailure(ApiFailureKind.sessionExpired);
    }
    if (!_session!.access.expiresAt.isAfter(DateTime.now().toUtc())) {
      await _refreshAccess(epoch);
    }
    _check(epoch);
    try {
      final response = await request(_session!.access.value);
      _check(epoch);
      return response;
    } on ApiFailure catch (error) {
      _check(epoch);
      if (error.sessionRevoked) rethrow;
      if (error.status != 401 ||
          (currentPasswordRequest && error.code == 'AUTHENTICATION_FAILED')) {
        rethrow;
      }
      // A credential mutation must never be replayed automatically.
      if (currentPasswordRequest) {
        throw const ApiFailure(ApiFailureKind.sessionExpired);
      }
      await _refreshAccess(epoch);
      _check(epoch);
      try {
        final response = await request(_session!.access.value);
        _check(epoch);
        return response;
      } on ApiFailure catch (retryError) {
        _check(epoch);
        if (retryError.sessionRevoked) rethrow;
        if (retryError.status == 401) {
          throw const ApiFailure(ApiFailureKind.sessionExpired);
        }
        rethrow;
      }
    }
  }

  Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) => _perform((epoch) async {
    if (_session == null ||
        stage != AuthStage.changePassword ||
        _profile?.mustChangePassword != true) {
      return;
    }
    late final AccessToken replacement;
    try {
      replacement = await _authorized(
        (token) => _api.changePassword(token, currentPassword, newPassword),
        epoch,
        currentPasswordRequest: true,
      );
    } on ApiFailure catch (error) {
      // The mutation may have succeeded even when its response was lost.
      // Sign in with the new credential rather than submitting it again.
      if (error.kind == ApiFailureKind.network ||
          error.kind == ApiFailureKind.invalidResponse) {
        await _forget(epoch);
      }
      rethrow;
    }
    _check(epoch);
    // The backend revoked previous refresh tokens. Recovery must not repeat POST.
    _session = StoredSession(access: replacement, passwordChangePending: true);
    stage = AuthStage.finishingPasswordChange;
    _notify();
    try {
      await _persist(_session, epoch);
    } on ApiFailure {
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
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    final completed = StoredSession(
      access: _session!.access,
      refresh: _session!.refresh,
    );
    await _persist(completed, epoch);
    _check(epoch);
    _session = completed;
    _applyProfile(profile);
    _selectStage();
  }

  Future<void> logout({ApiFailure? reason}) async {
    if (_loggingOut || _disposed) return;
    _loggingOut = true;
    final previous = _session;
    final epoch = ++_epoch;
    _expiryTimer?.cancel();
    _session = null;
    _profile = null;
    stage = AuthStage.signedOut;
    busy = true;
    failure = reason;
    _notify();
    try {
      await _persist(null, epoch);
    } on ApiFailure catch (error) {
      if (!_disposed && epoch == _epoch) failure = reason ?? error;
    } on _Cancelled {
      // Disposal already removed the protected screen.
    }
    try {
      if (previous?.refresh case final refresh?
          when reason?.sessionRevoked != true) {
        await _api.logout(previous!.access.value, refresh.value);
      }
    } on Exception {
      // Local sign-out remains effective if server revocation is unavailable.
    } finally {
      _loggingOut = false;
      if (!_disposed && epoch == _epoch) {
        if (_credentialPolicy == null) {
          try {
            await _loadCredentialPolicy(epoch);
          } on Exception catch (error) {
            if (!_disposed && epoch == _epoch) {
              failure =
                  reason ??
                  (error is ApiFailure
                      ? error
                      : const ApiFailure(ApiFailureKind.network));
            }
          }
        }
        if (!_disposed && epoch == _epoch) {
          busy = false;
          _notify();
        }
      }
    }
  }

  void clearFailure() {
    if (failure == null || busy) return;
    failure = null;
    _notify();
  }

  Future<void> _loadCredentialPolicy(int epoch) async {
    _credentialPolicy = null;
    final policy = await _api.credentialPolicy();
    _check(epoch);
    _credentialPolicy = policy;
  }

  Future<void> reloadCredentialPolicy() => _perform(
    _loadCredentialPolicy,
    preserveFailure: failure?.sessionRevoked == true,
  );

  /// Read current permissions without invalidating a concurrent scan/write.
  /// Repeated resume/403 events share the same identity request.
  Future<void> refreshProfile() async {
    if (_profileRefresh case final pending?) return pending;
    if (_disposed ||
        busy ||
        _session == null ||
        stage != AuthStage.authenticated) {
      return;
    }
    final operation = _loadCurrentProfile(_epoch);
    _profileRefresh = operation;
    try {
      await operation;
    } finally {
      if (identical(_profileRefresh, operation)) _profileRefresh = null;
    }
  }

  Future<void> _loadCurrentProfile(int epoch) async {
    try {
      final profile = await _authorized(_api.profile, epoch);
      _check(epoch);
      _applyProfile(profile);
      if (profile.mustChangePassword && !_session!.passwordChangePending) {
        _session = StoredSession(access: _session!.access);
        await _persist(_session, epoch);
        await _loadCredentialPolicy(epoch);
      }
      _selectStage();
      failure = null;
      _scheduleExpiry();
      _notify();
    } on _Cancelled {
      // Sign-out or a newer authentication operation owns the session now.
    } on ApiFailure catch (error) {
      if (_disposed || epoch != _epoch) return;
      if (error.sessionRevoked || error.kind == ApiFailureKind.sessionExpired) {
        await logout(reason: error);
      } else if (error.status == 403 || error.kind == ApiFailureKind.access) {
        // Unlike a resource denial, denied /auth/me means PAD access was withdrawn.
        await logout(
          reason: const ApiFailure(
            ApiFailureKind.sessionExpired,
            code: 'ACCESS_CHANGED',
          ),
        );
      } else {
        failure = error;
        _notify();
      }
    } on Exception {
      if (!_disposed && epoch == _epoch) {
        failure = const ApiFailure(ApiFailureKind.network);
        _notify();
      }
    }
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
    _applyProfile(profile);
    if (profile.mustChangePassword && !_session!.passwordChangePending) {
      _session = StoredSession(access: _session!.access);
      await _persist(_session, epoch);
      await _loadCredentialPolicy(epoch);
    }
    _selectStage();
  }, clearOnError: true);

  void resume() {
    if (!busy &&
        (stage == AuthStage.signedOut || stage == AuthStage.changePassword)) {
      unawaited(reloadCredentialPolicy());
      return;
    }
    if (!busy && _session != null && stage == AuthStage.authenticated) {
      if (!_session!.access.expiresAt.isAfter(DateTime.now().toUtc())) {
        unawaited(_renewSession());
      } else {
        unawaited(refreshProfile());
      }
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
