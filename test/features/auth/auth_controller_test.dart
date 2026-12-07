import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';

import '../../support/auth_fakes.dart';

void main() {
  late FakeAuthApi api;
  late MemorySessionStore store;
  late AuthController controller;

  setUp(() {
    api = FakeAuthApi();
    store = MemorySessionStore();
    controller = AuthController(api: api, store: store);
  });
  tearDown(() => controller.dispose());

  test(
    'fresh startup loads policy without making authenticated requests',
    () async {
      await controller.initialize();
      expect(controller.stage, AuthStage.signedOut);
      expect(api.calls, isEmpty);
      expect(api.policyCalls, 1);
    },
  );

  test('login loads the profile before issuing a refresh token', () async {
    await controller.signIn('operator', 'a secret');
    expect(api.calls, ['login', 'me', 'refresh-tokens']);
    expect(controller.stage, AuthStage.authenticated);
    expect(store.value?.refresh, isNotNull);
    expect(jsonEncode(store.value!.toJson()), isNot(contains('a secret')));
  });

  test(
    'accounts without a required change cannot submit a password change',
    () async {
      await controller.signIn('operator', 'old');
      await controller.changePassword('old', 'new');
      expect(controller.stage, AuthStage.authenticated);
      expect(api.calls, isNot(contains('change-password')));
    },
  );

  test(
    'initial-password accounts cannot skip the change screen or issue refresh tokens',
    () async {
      api.mustChangePassword = true;
      await controller.signIn('operator', 'initial secret');
      expect(api.calls, ['login', 'me']);
      expect(controller.stage, AuthStage.changePassword);
      expect(store.value?.refresh, isNull);

      await controller.changePassword('initial secret', 'replacement secret');
      expect(api.calls, [
        'login',
        'me',
        'change-password',
        'refresh-tokens',
        'me',
      ]);
      expect(controller.stage, AuthStage.authenticated);
      expect(store.value?.passwordChangePending, isFalse);
      expect(store.value!.access.value, 'replacement-access');
      expect(
        api.authorizedTokens.sublist(1),
        everyElement('replacement-access'),
      );
      expect(jsonEncode(store.value!.toJson()), isNot(contains('secret')));
    },
  );

  test(
    'failed finishing is recoverable without submitting the password twice',
    () async {
      api.mustChangePassword = true;
      await controller.signIn('operator', 'old');
      api.issueFailures = 1;
      await controller.changePassword('old', 'new');
      expect(controller.stage, AuthStage.finishingPasswordChange);
      expect(store.value?.passwordChangePending, isTrue);
      expect(store.value?.refresh, isNull);
      expect(api.changes, 1);

      await controller.finishPasswordChange();
      expect(controller.stage, AuthStage.authenticated);
      expect(api.changes, 1);
      expect(store.value?.passwordChangePending, isFalse);
    },
  );

  test(
    'saved completion state survives restart without changing the password again',
    () async {
      store.value = StoredSession(
        access: testAccess(),
        passwordChangePending: true,
      );
      await controller.initialize();
      expect(controller.stage, AuthStage.finishingPasswordChange);
      expect(api.calls, ['me']);
      await controller.finishPasswordChange();
      expect(api.calls, ['me', 'refresh-tokens', 'me']);
      expect(api.changes, 0);
      expect(controller.stage, AuthStage.authenticated);
    },
  );

  test(
    'profile retry after password change reuses the new refresh token',
    () async {
      api.mustChangePassword = true;
      await controller.signIn('operator', 'old');
      api.profileFailures = 1;
      await controller.changePassword('old', 'new');
      expect(controller.stage, AuthStage.finishingPasswordChange);
      final issued = api.calls.where((call) => call == 'refresh-tokens').length;
      await controller.finishPasswordChange();
      expect(
        api.calls.where((call) => call == 'refresh-tokens').length,
        issued,
      );
      expect(api.changes, 1);
      expect(controller.stage, AuthStage.authenticated);
    },
  );

  test(
    'wrong current password keeps the required change screen without refreshing',
    () async {
      api.mustChangePassword = true;
      await controller.signIn('operator', 'old');
      api.changeFailure = const ApiFailure(
        ApiFailureKind.credentials,
        status: 401,
        code: 'AUTHENTICATION_FAILED',
      );
      await controller.changePassword('wrong', 'new');
      expect(controller.stage, AuthStage.changePassword);
      expect(controller.failure?.kind, ApiFailureKind.credentials);
      expect(api.calls, isNot(contains('refresh')));
      expect(store.value?.refresh, isNull);
    },
  );

  test(
    'logout clears local credentials even when server revocation fails',
    () async {
      await controller.signIn('operator', 'old');
      api.failLogout = true;
      await controller.logout();
      expect(api.calls.last, 'logout');
      expect(store.value, isNull);
      expect(controller.stage, AuthStage.signedOut);
      expect(controller.displayName, isEmpty);
    },
  );

  test('a late login response cannot undo logout', () async {
    api.loginGate = Completer<AccessToken>();
    final login = controller.signIn('operator', 'old');
    await Future<void>.delayed(Duration.zero);
    await controller.logout();
    api.loginGate!.complete(testAccess());
    await login;
    expect(store.value, isNull);
    expect(controller.stage, AuthStage.signedOut);
    expect(api.calls, ['login']);
  });

  test(
    'restoration renews an expired access token before loading the profile',
    () async {
      store.value = testSession(expired: true);
      await controller.initialize();
      expect(api.calls, ['refresh', 'me']);
      expect(controller.stage, AuthStage.authenticated);
    },
  );

  test('an expired limited session requires sign-in again', () async {
    store.value = StoredSession(access: testAccess(expired: true));
    await controller.initialize();
    expect(api.calls, isEmpty);
    expect(controller.stage, AuthStage.signedOut);
    expect(controller.failure?.kind, ApiFailureKind.sessionExpired);
    expect(store.value, isNull);
  });

  test('failed secure persistence cannot open the scanner', () async {
    store.failWrites = true;
    await controller.signIn('operator', 'secret');
    expect(controller.stage, AuthStage.signedOut);
    expect(controller.failure?.kind, ApiFailureKind.storage);
    expect(store.value, isNull);
  });

  test(
    'a lost credential change response signs out without replaying the mutation',
    () async {
      api.mustChangePassword = true;
      await controller.signIn('operator', 'old');
      api.changeFailure = const ApiFailure(ApiFailureKind.network);
      await controller.changePassword('old', 'new');
      expect(controller.stage, AuthStage.signedOut);
      expect(store.value, isNull);
      expect(
        api.calls.where((call) => call == 'change-password'),
        hasLength(1),
      );
      expect(api.calls, isNot(contains('refresh')));
    },
  );

  test(
    'an invalidated change token requires sign-in without retrying the mutation',
    () async {
      api.mustChangePassword = true;
      await controller.signIn('operator', 'old');
      api.changeFailure = const ApiFailure(
        ApiFailureKind.credentials,
        status: 401,
        code: 'TOKEN_INVALID',
      );
      await controller.changePassword('old', 'new');
      expect(controller.stage, AuthStage.signedOut);
      expect(
        api.calls.where((call) => call == 'change-password'),
        hasLength(1),
      );
      expect(api.calls, isNot(contains('refresh')));
    },
  );

  test(
    'policy reload failure removes old rules until retry succeeds',
    () async {
      await controller.initialize();
      expect(controller.credentialPolicy!.isPin, isTrue);
      api.policyFailure = const ApiFailure(ApiFailureKind.network);
      await controller.reloadCredentialPolicy();
      expect(controller.credentialPolicy, isNull);
      api.policyFailure = null;
      api.policyResponse = testCredentialPolicy(
        mode: 'PASSWORD',
        min: 8,
        max: 64,
      );
      await controller.reloadCredentialPolicy();
      expect(controller.credentialPolicy!.newCredential.minLength, 8);
    },
  );
}
