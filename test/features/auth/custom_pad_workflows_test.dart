import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/app/app.dart';
import 'package:nw_pad/app/production_workspace.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
import 'package:nw_pad/features/lots/presentation/lot_receiving_page.dart';
import '../../support/auth_fakes.dart';
import '../../support/receiving_api_fake.dart';
import 'auth_access_flow_test.dart' show PendingNfc, EmptyStyles;

AuthProfile customProfile(String workflow) => AuthProfile(
  username: 'custom',
  displayName: 'Custom user',
  mustChangePassword: false,
  role: 'CUSTOM_FACTORY',
  padWorkflow: workflow,
  moduleKeys: workflow == 'PREPARATION_DISPATCH'
      ? {'newstyle', 'lots', 'process', 'tags', 'storage', 'trolleys'}
      : {},
);

void main() {
  test('profile parses only supported workflow metadata', () {
    final data = <String, Object?>{
      'username': 'custom',
      'display_name': 'Custom',
      'enabled': true,
      'status': 'ACTIVE',
      'must_change_password': false,
      'clientType': 'PAD',
      'role': 'CUSTOM_FACTORY',
      'modules': <Object?>[],
      'padWorkflow': 'PROCESS_EXECUTION',
    };
    expect(
      AuthProfile.fromResponse(data).effectivePadWorkflow,
      'PROCESS_EXECUTION',
    );
    expect(
      () => AuthProfile.fromResponse({...data, 'padWorkflow': 'ADMIN'}),
      throwsA(isA<ApiFailure>()),
    );
  });
  test(
    'workflow changes discard the prior workspace without changing the role code',
    () async {
      final api = FakeAuthApi()
        ..profileOverride = customProfile('PROCESS_EXECUTION');
      final auth = AuthController(api: api, store: MemorySessionStore());
      addTearDown(auth.dispose);
      await auth.signIn('custom', '1234');
      expect(auth.isProcessManager, isTrue);
      final revision = auth.workspaceRevision;
      api.profileOverride = customProfile('PREPARATION_DISPATCH');
      await auth.refreshProfile();
      expect(auth.workspaceRevision, greaterThan(revision));
      expect(auth.isStyleConfigurator, isTrue);
      expect(auth.isProcessManager, isFalse);
      expect(auth.canManageTags, isTrue);
    },
  );
  testWidgets('custom preparation role opens the preparation workspace', (
    tester,
  ) async {
    final api = FakeAuthApi()
      ..profileOverride = customProfile('PREPARATION_DISPATCH');
    final auth = AuthController(api: api, store: MemorySessionStore());
    final resource = EmptyStyles();
    await auth.signIn('custom', '1234');
    await tester.pumpWidget(
      NwPadApp(
        nfcService: PendingNfc(),
        authController: auth,
        resourceClient: AuthenticatedApiClient(
          transport: resource,
          session: auth,
        ),
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ProductionWorkspace), findsOneWidget);
    expect(find.byType(LotReceivingPage), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('custom execution role opens the receiving workspace', (
    tester,
  ) async {
    final api = ReceivingApiFake();
    final authApi = FakeAuthApi()
      ..profileOverride = customProfile('PROCESS_EXECUTION');
    final auth = AuthController(api: authApi, store: MemorySessionStore());
    await auth.signIn('custom', '1234');
    await tester.pumpWidget(
      NwPadApp(
        nfcService: PendingNfc(),
        authController: auth,
        resourceClient: AuthenticatedApiClient(transport: api, session: auth),
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LotReceivingPage), findsOneWidget);
    expect(find.byType(ProductionWorkspace), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
