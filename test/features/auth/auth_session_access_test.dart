import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
import '../../support/auth_fakes.dart';

const deactivated = ApiFailure(
  ApiFailureKind.credentials,
  status: 401,
  code: 'ACCOUNT_DEACTIVATED',
  message: 'Your account has been deactivated',
);
AuthProfile profile({
  String role = 'PROCESS_MANAGER',
  Set<String> modules = const {},
  Set<String> scope = const {},
}) => AuthProfile(
  username: 'operator',
  displayName: 'Operator',
  mustChangePassword: false,
  role: role,
  moduleKeys: modules,
  processScope: scope,
);

void main() {
  late FakeAuthApi api;
  late MemorySessionStore store;
  late AuthController auth;
  setUp(() {
    api = FakeAuthApi();
    store = MemorySessionStore();
    auth = AuthController(api: api, store: store);
  });
  tearDown(() => auth.dispose());
  test(
    'role access change signs out on the next resource action without refreshing',
    () async {
      await auth.signIn('operator', '1234');
      api.calls.clear();
      final error = const ApiFailure(
        ApiFailureKind.credentials,
        status: 401,
        code: 'ACCESS_CHANGED',
      );
      await expectLater(
        auth.authorize<void>((_) async => throw error),
        throwsA(same(error)),
      );
      expect(api.calls, isEmpty);
      expect(auth.stage, AuthStage.signedOut);
      expect(store.value, isNull);
      expect(auth.failure?.accessChanged, isTrue);
      await auth.reloadCredentialPolicy();
      expect(auth.failure?.accessChanged, isTrue);
    },
  );
  test('role access change on refresh cannot revive an old session', () async {
    store.value = testSession(expired: true);
    api.refreshFailure = const ApiFailure(
      ApiFailureKind.credentials,
      status: 401,
      code: 'ACCESS_CHANGED',
    );
    await auth.initialize();
    expect(api.calls, ['refresh']);
    expect(auth.stage, AuthStage.signedOut);
    expect(store.value, isNull);
    expect(auth.failure?.accessChanged, isTrue);
  });
  test(
    'deactivation clears tokens and preserves reason without refresh or logout requests',
    () async {
      await auth.signIn('operator', '1234');
      api.calls.clear();
      var attempts = 0;
      await expectLater(
        auth.authorize<void>((_) async {
          attempts++;
          throw deactivated;
        }),
        throwsA(same(deactivated)),
      );
      expect(attempts, 1);
      expect(api.calls, isEmpty);
      expect(auth.stage, AuthStage.signedOut);
      expect(store.value, isNull);
      expect(auth.failure?.accountDeactivated, isTrue);
      await auth.reloadCredentialPolicy();
      expect(auth.failure?.accountDeactivated, isTrue);
    },
  );
  test(
    'deactivation while refreshing an expired token keeps its specific reason',
    () async {
      store.value = testSession(expired: true);
      api.refreshFailure = deactivated;
      await auth.initialize();
      expect(api.calls, ['refresh']);
      expect(auth.stage, AuthStage.signedOut);
      expect(store.value, isNull);
      expect(auth.failure?.code, 'ACCOUNT_DEACTIVATED');
    },
  );
  test(
    'deactivation from refreshed profile signs out without another refresh',
    () async {
      await auth.signIn('operator', '1234');
      api.calls.clear();
      api.profileFailure = deactivated;
      await auth.refreshProfile();
      expect(api.calls, ['me']);
      expect(auth.stage, AuthStage.signedOut);
      expect(auth.failure?.accountDeactivated, isTrue);
      expect(store.value, isNull);
    },
  );
  test(
    'reactivation requires new login and loads current role and modules',
    () async {
      await auth.signIn('operator', '1234');
      await expectLater(
        auth.authorize<void>((_) async => throw deactivated),
        throwsA(isA<ApiFailure>()),
      );
      api.calls.clear();
      api.profileOverride = profile(
        role: 'STYLE_CONFIGURATOR',
        modules: {'lots'},
      );
      await auth.signIn('operator', '1234');
      expect(api.calls, ['login', 'me', 'refresh-tokens']);
      expect(auth.stage, AuthStage.authenticated);
      expect(auth.isStyleConfigurator, isTrue);
      expect(auth.hasModule('lots'), isTrue);
      expect(auth.failure, isNull);
    },
  );
  test(
    'ordinary 403 refreshes access without signing out or replaying the rejected write',
    () async {
      await auth.signIn('operator', '1234');
      api.calls.clear();
      var writes = 0;
      await expectLater(
        auth.authorize<void>((_) async {
          writes++;
          throw const ApiFailure(ApiFailureKind.access, status: 403);
        }),
        throwsA(isA<ApiFailure>()),
      );
      expect(writes, 1);
      expect(api.calls, ['me']);
      expect(auth.stage, AuthStage.authenticated);
      expect(store.value, isNotNull);
    },
  );
  test(
    'resume refreshes permissions with an unexpired token and invalidates changed work scope',
    () async {
      api.profileOverride = profile(scope: {'station-a/wash'});
      await auth.signIn('operator', '1234');
      final revision = auth.workspaceRevision;
      api.calls.clear();
      api.profileGate = Completer<AuthProfile>();
      auth.resume();
      await Future<void>.delayed(Duration.zero);
      expect(api.calls, ['me']);
      api.profileGate!.complete(profile(scope: {'station-b/dry'}));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(auth.workspaceRevision, greaterThan(revision));
      expect(auth.stage, AuthStage.authenticated);
    },
  );
  test(
    'unchanged profile retains workspace while role and module changes discard it',
    () async {
      api.profileOverride = profile(
        modules: {'lots'},
        scope: {'one/a', 'two/b'},
      );
      await auth.signIn('operator', '1234');
      final revision = auth.workspaceRevision;
      api.profileOverride = profile(
        modules: {'lots'},
        scope: {'two/b', 'one/a'},
      );
      await auth.refreshProfile();
      expect(auth.workspaceRevision, revision);
      api.profileOverride = profile(
        role: 'STYLE_CONFIGURATOR',
        modules: {'lots'},
      );
      await auth.refreshProfile();
      expect(auth.workspaceRevision, revision + 1);
      expect(auth.isStyleConfigurator, isTrue);
      api.profileOverride = profile(
        role: 'STYLE_CONFIGURATOR',
        modules: {'lots', 'tags'},
      );
      await auth.refreshProfile();
      expect(auth.workspaceRevision, revision + 2);
      expect(auth.canManageTags, isTrue);
    },
  );
  test(
    'denied profile access clears the session after PAD access is withdrawn',
    () async {
      await auth.signIn('operator', '1234');
      api.profileFailure = const ApiFailure(ApiFailureKind.access, status: 403);
      await auth.refreshProfile();
      expect(auth.stage, AuthStage.signedOut);
      expect(store.value, isNull);
      expect(auth.failure?.code, 'ACCESS_CHANGED');
    },
  );
  test(
    'temporary profile refresh failure does not discard a valid session',
    () async {
      await auth.signIn('operator', '1234');
      final revision = auth.workspaceRevision;
      api.profileFailure = const ApiFailure(ApiFailureKind.network);
      await auth.refreshProfile();
      expect(auth.stage, AuthStage.authenticated);
      expect(store.value, isNotNull);
      expect(auth.workspaceRevision, revision);
      api.profileFailure = null;
      await auth.refreshProfile();
      expect(auth.failure, isNull);
    },
  );
  test(
    'unchanged profile refresh preserves an in-flight resource write',
    () async {
      await auth.signIn('operator', '1234');
      final response = Completer<String>();
      final write = auth.authorize((_) => response.future);
      await auth.refreshProfile();
      response.complete('saved');
      expect(await write, 'saved');
      expect(auth.stage, AuthStage.authenticated);
    },
  );

  test('concurrent resume checks share one pending profile request', () async {
    await auth.signIn('operator', '1234');
    api.calls.clear();
    api.profileGate = Completer<AuthProfile>();
    final first = auth.refreshProfile(), second = auth.refreshProfile();
    expect(api.calls, ['me']);
    api.profileGate!.complete(profile());
    await Future.wait([first, second]);
    expect(api.calls, ['me']);
  });

  test('a stale deactivation response cannot sign out a new login', () async {
    await auth.signIn('operator', '1234');
    final reply = Completer<void>();
    final old = auth.authorize<void>((_) => reply.future);
    final failed = expectLater(old, throwsA(isA<Exception>()));
    await auth.logout();
    await auth.signIn('operator', '5678');
    reply.completeError(deactivated);
    await failed;
    expect(auth.stage, AuthStage.authenticated);
    expect(store.value, isNotNull);
    expect(auth.failure, isNull);
  });
  test(
    'a late permission response cannot restore a signed-out workspace',
    () async {
      await auth.signIn('operator', '1234');
      api.profileGate = Completer<AuthProfile>();
      final pending = auth.refreshProfile();
      await Future<void>.delayed(Duration.zero);
      await auth.logout();
      api.profileGate!.complete(profile(role: 'STYLE_CONFIGURATOR'));
      await pending;
      expect(auth.stage, AuthStage.signedOut);
      expect(store.value, isNull);
    },
  );
  test(
    'profile accepts assignment-free configurators and tracks only active explicit process pairs',
    () {
      final response = <String, Object?>{
        'username': 'config',
        'display_name': 'Config',
        'enabled': true,
        'status': 'ACTIVE',
        'must_change_password': false,
        'clientType': 'PAD',
        'role': 'STYLE_CONFIGURATOR',
        'modules': <Object?>[],
        'processAssignments': <Object?>[],
      };
      expect(AuthProfile.fromResponse(response).processScope, isEmpty);
      response['role'] = 'PROCESS_MANAGER';
      response['processAssignments'] = [
        {
          'processId': 'wash',
          'stationId': 'one',
          'activeOnShift': true,
          'processActive': true,
          'stationActive': true,
        },
        {
          'processId': 'dry',
          'stationId': 'two',
          'activeOnShift': true,
          'processActive': false,
          'stationActive': true,
        },
      ];
      expect(AuthProfile.fromResponse(response).processScope, {'one/wash'});
      response['processAssignments'] = [
        {'processId': 'bad'},
      ];
      expect(
        () => AuthProfile.fromResponse(response),
        throwsA(isA<ApiFailure>()),
      );
      response['processAssignments'] = [];
      response['enabled'] = false;
      response['status'] = 'INACTIVE';
      expect(
        () => AuthProfile.fromResponse(response),
        throwsA(
          isA<ApiFailure>().having(
            (e) => e.accountDeactivated,
            'deactivation',
            isTrue,
          ),
        ),
      );
    },
  );
}
