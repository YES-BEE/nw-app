import 'dart:async';

import 'package:nw_pad/features/auth/domain/auth_api.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';
import 'package:nw_pad/features/auth/domain/credential_policy.dart';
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
  Map<String, Object?> policyResponse = testCredentialPolicy();
  ApiFailure? policyFailure;
  Completer<CredentialPolicy>? policyGate;
  int policyCalls = 0;
  final authorizedTokens = <String>[];
  String activeToken = 'test-access';

  @override
  Future<CredentialPolicy> credentialPolicy() async {
    policyCalls++;
    if (policyFailure case final failure?) throw failure;
    return policyGate == null
        ? CredentialPolicy.fromJson(policyResponse)
        : await policyGate!.future;
  }

  void _checkAccess(String token) {
    authorizedTokens.add(token);
    if (token != activeToken) {
      throw const ApiFailure(ApiFailureKind.credentials, status: 401);
    }
  }

  bool mustChangePassword = false;
  bool failLogout = false;
  int issueFailures = 0;
  int profileFailures = 0;
  int changes = 0;
  ApiFailure? loginFailure;
  ApiFailure? profileFailure;
  ApiFailure? refreshFailure;
  AuthProfile? profileOverride;
  Completer<AuthProfile>? profileGate;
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
    final token = loginGate == null ? testAccess() : await loginGate!.future;
    activeToken = token.value;
    return token;
  }

  @override
  Future<AuthProfile> profile(String accessToken) async {
    _checkAccess(accessToken);
    calls.add('me');
    if (profileFailure case final failure?) throw failure;
    if (profileGate case final gate?) return gate.future;
    if (profileOverride case final profile?) return profile;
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
    _checkAccess(accessToken);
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
    if (refreshFailure case final failure?) throw failure;
    return AccessToken(activeToken, testAccess().expiresAt);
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
    activeToken = 'replacement-access';
    return AccessToken(activeToken, testAccess().expiresAt);
  }

  @override
  Future<void> logout(String accessToken, String refreshToken) async {
    calls.add('logout');
    if (failLogout) throw const ApiFailure(ApiFailureKind.network);
  }

  @override
  void close() {}
}

Map<String, Object?> testCredentialPolicy({
  String mode = 'PIN',
  int min = 12,
  int max = 128,
}) => {
  'mode': mode,
  'minLength': mode == 'PIN' ? 4 : min,
  'maxLength': mode == 'PIN' ? 4 : max,
  'digitsOnly': mode == 'PIN',
  'policyVersion': mode == 'PIN'
      ? 'PIN:4:4:ASCII:v1'
      : 'PASSWORD:$min:$max:CODE_POINTS:v1',
  'lengthUnit': 'UNICODE_CODE_POINTS',
  'blankAllowed': false,
  'preserveWhitespace': true,
  'existingCredential': {
    'minLength': mode == 'PIN' ? 4 : min,
    'maxLength': mode == 'PIN' ? 4 : max,
    'digitsOnly': mode == 'PIN',
  },
};

AuthController createAuthenticatedController() => AuthController(
  api: FakeAuthApi(),
  store: MemorySessionStore(testSession()),
);
