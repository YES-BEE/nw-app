import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/features/auth/data/run_session_store.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';

import '../../support/auth_fakes.dart';

void main() {
  test('old persisted credentials are discarded on a new app run', () async {
    final previous = MemorySessionStore(testSession());
    final store = RunSessionStore(previousStore: previous);
    expect(await store.read(), isNull);
    expect(previous.value, isNull);
  });

  test('credentials stay in memory and cannot restore a new app run', () async {
    final previous = MemorySessionStore();
    final firstRun = RunSessionStore(previousStore: previous);
    final session = testSession();
    await firstRun.write(session);
    expect(await firstRun.read(), same(session));
    expect(previous.value, isNull);

    final nextRun = RunSessionStore(previousStore: previous);
    expect(await nextRun.read(), isNull);
    await firstRun.clear();
    expect(await firstRun.read(), isNull);
  });

  test(
    'resume keeps login but a new controller and store require sign in',
    () async {
      final previous = MemorySessionStore();
      final api = FakeAuthApi();
      final first = AuthController(
        api: api,
        store: RunSessionStore(previousStore: previous),
      );
      await first.initialize();
      await first.signIn('operator', 'password');
      first.resume();
      expect(first.stage, AuthStage.authenticated);
      first.dispose();

      final nextApi = FakeAuthApi();
      final next = AuthController(
        api: nextApi,
        store: RunSessionStore(previousStore: previous),
      );
      addTearDown(next.dispose);
      await next.initialize();
      expect(next.stage, AuthStage.signedOut);
      expect(nextApi.calls, isEmpty);
    },
  );
}
