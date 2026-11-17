import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/core/network/api_failure.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
import '../support/auth_fakes.dart';

class TestTransport implements ResourceApi {
  TestTransport(this.failure);
  final ApiFailure failure;
  int calls = 0;
  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    calls++;
    if (calls == 1) throw failure;
    return {'ok': true};
  }
}

void main() {
  test('resource 401 refreshes the session and retries once', () async {
    final api = FakeAuthApi();
    final auth = AuthController(api: api, store: MemorySessionStore());
    addTearDown(auth.dispose);
    await auth.signIn('operator', 'secret');
    final transport = TestTransport(
      const ApiFailure(ApiFailureKind.request, status: 401),
    );
    final client = AuthenticatedApiClient(transport: transport, session: auth);
    expect(await client.get('styles'), {'ok': true});
    expect(transport.calls, 2);
    expect(api.calls.where((call) => call == 'refresh'), hasLength(1));
  });

  test('uncertain write failure is not automatically retried', () async {
    final api = FakeAuthApi();
    final auth = AuthController(api: api, store: MemorySessionStore());
    addTearDown(auth.dispose);
    await auth.signIn('operator', 'secret');
    final transport = TestTransport(const ApiFailure(ApiFailureKind.network));
    final client = AuthenticatedApiClient(transport: transport, session: auth);
    await expectLater(
      client.request(
        'lots/lot-1/trolley',
        method: 'PUT',
        body: {'trolleyId': 'trolley-1'},
      ),
      throwsA(isA<ApiFailure>()),
    );
    expect(transport.calls, 1);
    expect(api.calls, isNot(contains('refresh')));
  });
}
