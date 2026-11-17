import '../support/test_app.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/app/production_workspace.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';

import '../support/auth_fakes.dart';
import '../support/production_api_fake.dart';

void main() {
  testWidgets('returning from lots preserves previously loaded style pages', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = ProductionApiFake()..paginated = true;
    final auth = AuthController(api: api, store: MemorySessionStore());
    await auth.signIn('creator', 'secret');
    await tester.pumpWidget(
      TestApp(
        home: ProductionWorkspace(
          client: AuthenticatedApiClient(transport: api, session: auth),
          auth: auth,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(api.styleRequests.length, 2);
    await tester.tap(find.text('View lots').first);
    await tester.pumpAndSettle();
    expect(find.text('LOT-01'), findsOneWidget);
    expect(find.text('My styles'), findsNothing);
    await tester.tap(find.byTooltip('Back to styles'));
    await tester.pumpAndSettle();
    expect(find.text('STYLE-01'), findsOneWidget);
    expect(find.text('STYLE-02'), findsOneWidget);
    expect(find.text('Load more'), findsNothing);
    expect(api.styleRequests.length, 2);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });
}
