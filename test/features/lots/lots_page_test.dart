import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:nw_pad/features/auth/domain/auth_api.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
import 'package:nw_pad/features/lots/presentation/lots_page.dart';
import '../../support/auth_fakes.dart';

class LotsApi extends FakeAuthApi implements LotApi {
  bool linked = false;
  @override
  Future<AuthProfile> profile(String token) async => const AuthProfile(
    username: 'creator',
    displayName: 'Creator',
    mustChangePassword: false,
    role: 'STYLE_CONFIGURATOR',
  );
  @override
  Future<Map<String, Object?>> lotRequest(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    expect(token, 'test-access');
    if (method == 'PUT') {
      expect(path, 'lots/lot-1/trolley');
      expect(body, {'trolleyId': 'trolley-1'});
      linked = true;
      return {};
    }
    if (path == 'styles?page=0&size=100') {
      return {
        'items': [
          {
            'id': 'style-1',
            'style_number': 'STYLE-01',
            'status': 'IN_PRODUCTION',
          },
        ],
        'totalElements': 1,
      };
    }
    if (path.startsWith('trolleys/available')) {
      return {
        'items': [
          {'id': 'trolley-1', 'code': 'T-01'},
        ],
        'totalElements': 1,
      };
    }
    expect(path, 'styles/style-1/lots?page=0&size=100');
    return {
      'items': [
        {
          'id': 'lot-1',
          'lot_number': 'LOT-01',
          'style_number': 'STYLE-01',
          'status': 'READY',
          if (linked) 'trolley_id': 'trolley-1',
          if (linked) 'trolley_code': 'T-01',
        },
      ],
      'totalElements': 1,
    };
  }
}

void main() {
  testWidgets('creator selects a lot and trolley and sees updated assignment', (
    tester,
  ) async {
    final api = LotsApi();
    final auth = AuthController(api: api, store: MemorySessionStore());
    await auth.signIn('creator', 'secret');
    expect(auth.isStyleConfigurator, isTrue);
    await tester.pumpWidget(MaterialApp(home: LotsPage(auth: auth)));
    await tester.pumpAndSettle();
    expect(find.text('Scan NFC'), findsNothing);
    expect(find.text('LOT-01'), findsNothing);
    await tester.tap(find.text('STYLE-01'));
    await tester.pumpAndSettle();
    expect(find.text('LOT-01'), findsOneWidget);
    await tester.tap(find.text('Link trolley'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('T-01'));
    await tester.pumpAndSettle();
    expect(api.linked, isTrue);
    expect(find.text('Linked'), findsOneWidget);
    expect(find.text('Trolley linked successfully.'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to styles'));
    await tester.pumpAndSettle();
    expect(find.text('STYLE-01'), findsOneWidget);
    expect(find.text('LOT-01'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });
}
