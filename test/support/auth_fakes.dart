import 'dart:async';

import 'package:nw_pad/features/auth/domain/auth_api.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';

AccessToken testAccess({bool expired = false}) => AccessToken(
  'test-access',
  DateTime.now().toUtc().add(Duration(hours: expired ? -1 : 1)),
);

RefreshToken testRefresh() => RefreshToken(
  'test-refresh',
  DateTime.now().toUtc().add(const Duration(days: 1)),
);

StoredSession testSession({bool expired = false}) => StoredSession(
  access: testAccess(expired: expired),
  refresh: testRefresh(),
);

class MemorySessionStore implements SessionStore {
  MemorySessionStore([this.value]);

  StoredSession? value;
  bool failWrites = false;

  @override
  Future<StoredSession?> read() async => value;

  @override
  Future<void> write(StoredSession session) async {
    if (failWrites) throw Exception('Storage unavailable');
    value = session;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

class FakeAuthApi implements AuthApi {
  String? lastRefreshAccessToken;
  bool mustChangePassword = false;
  bool failLogout = false;
  int issueFailures = 0;
  int profileFailures = 0;
  int changes = 0;
  ApiFailure? loginFailure;
  ApiFailure? changeFailure;
  Completer<AccessToken>? loginGate;
  final calls = <String>[];
  String? lastLoginPassword;
  String? lastCurrentPassword;
  String? lastNewPassword;

  @override
  Future<AccessToken> login(String username, String password) async {
    lastLoginPassword = password;
    calls.add('login');
    if (loginFailure case final failure?) throw failure;
    return loginGate == null ? testAccess() : await loginGate!.future;
  }

  @override
  Future<AuthProfile> profile(String accessToken) async {
    calls.add('me');
    if (profileFailures > 0) {
      profileFailures--;
      throw const ApiFailure(ApiFailureKind.request, status: 503);
    }
    return AuthProfile(
      username: 'operator',
      displayName: 'Operator',
      mustChangePassword: mustChangePassword,
    );
  }

  @override
  Future<RefreshToken> issueRefreshToken(String accessToken) async {
    lastRefreshAccessToken = accessToken;
    calls.add('refresh-tokens');
    if (issueFailures > 0) {
      issueFailures--;
      throw const ApiFailure(ApiFailureKind.network);
    }
    return testRefresh();
  }

  @override
  Future<AccessToken> refresh(String refreshToken) async {
    calls.add('refresh');
    return testAccess();
  }

  @override
  Future<AccessToken> changePassword(
    String accessToken,
    String currentPassword,
    String newPassword,
  ) async {
    calls.add('change-password');
    lastCurrentPassword = currentPassword;
    lastNewPassword = newPassword;
    if (changeFailure case final failure?) throw failure;
    changes++;
    mustChangePassword = false;
    return AccessToken(
      'changed-access',
      DateTime.now().toUtc().add(const Duration(minutes: 15)),
    );
  }

  @override
  Future<void> logout(String accessToken, String refreshToken) async {
    calls.add('logout');
    if (failLogout) throw const ApiFailure(ApiFailureKind.network);
  }

  @override
  void close() {}
}

AuthController createAuthenticatedController() => AuthController(
  api: FakeAuthApi(),
  store: MemorySessionStore(testSession()),
);
