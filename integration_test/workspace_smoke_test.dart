import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/app/app.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
import 'package:nw_pad/features/nfc/domain/nfc_service.dart';
import '../test/support/auth_fakes.dart';

class SmokeApi extends FakeAuthApi implements ResourceApi {
  bool linked = false;

  @override
  Future<AuthProfile> profile(String accessToken) async => const AuthProfile(
    username: 'creator',
    displayName: 'Creator',
    mustChangePassword: false,
    role: 'STYLE_CONFIGURATOR',
    moduleKeys: {'lots', 'tags'},
  );

  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    if (path == 'nfc/resolve') {
      if (body?['uid'] == '00:00') {
        throw const ApiFailure(
          ApiFailureKind.request,
          code: 'UNKNOWN_NFC',
          status: 409,
        );
      }
      return {
        'uid': body!['uid'],
        'asset_type': 'TROLLEY',
        'trolley_id': 'trolley-1',
      };
    }
    if (method == 'PUT') {
      linked = true;
      return {
        'id': 'lot-1',
        'lot_number': 'LOT-01',
        'status': 'DISPATCHED',
        'current_route_sequence': 1,
        'trolley_id': 'trolley-1',
        'quantity': 100,
      };
    }
    if (path.startsWith('styles?')) {
      return {
        'items': [
          {
            'id': 'style-1',
            'style_number': 'STYLE-01',
            'total_quantity': 100,
            'status': 'RELEASED',
            'lot_count': 1,
            'lot_quantity': 100,
          },
        ],
        'page': 0,
        'size': 20,
        'totalElements': 1,
      };
    }
    if (path.startsWith('styles/style-1/lots?')) {
      return {
        'items': [
          if (!linked)
            {
              'id': 'lot-1',
              'lot_number': 'LOT-01',
              'status': 'READY',
              'current_route_sequence': 1,
              'quantity': 100,
              'trolley_id': null,
            },
        ],
        'page': 0,
        'size': 20,
        'totalElements': linked ? 0 : 1,
      };
    }
    throw StateError('Unexpected smoke-test request: $method $path');
  }
}

class SmokeNfc implements NfcService {
  Completer<ScanResult>? pending;
  @override
  Future<NfcStatus> availability() async => NfcStatus.enabled;
  @override
  Future<ScanResult> scan({required String readerMessage}) {
    pending = Completer<ScanResult>();
    return pending!.future;
  }

  void detect(String uid) =>
      pending!.complete(ScanResult(identifier: uid, scannedAt: DateTime.now()));
  @override
  Future<void> cancel() async {
    if (pending != null && !pending!.isCompleted) {
      pending!.completeError(const ScanCancelled());
    }
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('device smoke: login, lots, NFC failure/retry/link, logout', (
    tester,
  ) async {
    final api = SmokeApi();
    final auth = AuthController(api: api, store: MemorySessionStore());
    final nfc = SmokeNfc();
    await tester.pumpWidget(
      NwPadApp(
        authController: auth,
        nfcService: nfc,
        resourceClient: AuthenticatedApiClient(transport: api, session: auth),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'creator');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.ensureVisible(find.byType(FilledButton));
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.text('My styles'), findsOneWidget);
    await tester.ensureVisible(find.text('View lots'));
    await tester.tap(find.text('View lots'));
    await tester.pumpAndSettle();
    expect(find.text('LOT-01'), findsOneWidget);
    await tester.ensureVisible(find.text('Link trolley & dispatch'));
    await tester.tap(find.text('Link trolley & dispatch'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    nfc.detect('00:00');
    await tester.pumpAndSettle();
    expect(find.text('Tag not found in the system.'), findsOneWidget);
    await tester.ensureVisible(find.text('Scan NFC tag'));
    await tester.tap(find.text('Scan NFC tag'));
    await tester.pump();
    nfc.detect('04:AA:BB:CC');
    await tester.pumpAndSettle();
    expect(
      find.text('Trolley linked and lot dispatched successfully.'),
      findsOneWidget,
    );
    expect(find.text('LOT-01'), findsNothing);
    await tester.tap(find.byTooltip('Log out'));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox());
  });
}
