import '../support/test_app.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/app/production_workspace.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
import 'package:nw_pad/features/styles/presentation/style_picker_sheet.dart';

import '../support/auth_fakes.dart';
import '../support/production_api_fake.dart';

void main() {
  testWidgets('style filter switches lots and resets the previous lot search', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = ProductionApiFake()..variedCards = true;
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
    await tester.tap(find.text('View lots').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('No unlinked lots match your search.'), findsOneWidget);
    final searchBounds = tester.getRect(find.byType(TextField));
    final filterBounds = tester.getRect(
      find.byTooltip('Filter styles: STYLE-01'),
    );
    expect(filterBounds.left, greaterThan(searchBounds.right));
    expect(filterBounds.center.dy, closeTo(searchBounds.center.dy, 0.01));
    await tester.tap(find.byTooltip('Filter styles: STYLE-01'));
    await tester.pumpAndSettle();
    expect(find.text('Select style'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    await tester.tap(find.text('STYLE-02'));
    await tester.pumpAndSettle();
    expect(find.byType(StylePickerSheet), findsNothing);
    expect(find.byTooltip('Filter styles: STYLE-02'), findsOneWidget);
    expect(find.text('OTHER-LOT'), findsOneWidget);
    expect(find.text('LOT-01'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(
      api.resourceRequests.last,
      'styles/style-2/lots?page=0&size=10&trolleyLinked=false',
    );
    await tester.tap(find.byTooltip('Back to styles'));
    await tester.pumpAndSettle();
    expect(find.text('My styles'), findsOneWidget);
    expect(find.text('STYLE-01'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });

  testWidgets('style filter searches and pages independently from My styles', (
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
    await tester.tap(find.text('View lots').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Filter styles: STYLE-01'));
    await tester.pumpAndSettle();
    final sheet = find.byType(StylePickerSheet);
    final search = find.descendant(of: sheet, matching: find.byType(TextField));
    await tester.enterText(search, 'Denim & blue');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(
      api.styleRequests.last,
      'styles?page=1&size=10&search=Denim+%26+blue',
    );
    await tester.tap(find.text('FOUND-1'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Filter styles: FOUND-1'), findsOneWidget);
    expect(
      api.resourceRequests.last,
      'styles/result-1/lots?page=0&size=10&trolleyLinked=false',
    );
    await tester.tap(find.byTooltip('Back to styles'));
    await tester.pumpAndSettle();
    expect(find.text('STYLE-01'), findsOneWidget);
    expect(find.text('FOUND-1'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });

  testWidgets('dismissed or disposed picker leaves the lot selection intact', (
    tester,
  ) async {
    final api = ProductionApiFake();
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
    await tester.tap(find.text('View lots').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Filter styles: STYLE-01'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close style filter'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Filter styles: STYLE-01'), findsOneWidget);
    expect(
      api.resourceRequests.where((path) => path.contains('/lots')).length,
      1,
    );
    await tester.tap(find.byTooltip('Filter styles: STYLE-01'));
    await tester.pumpAndSettle();
    final search = find.descendant(
      of: find.byType(StylePickerSheet),
      matching: find.byType(TextField),
    );
    await tester.enterText(search, 'pending');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      api.styleRequests.any((path) => path.contains('search=pending')),
      isFalse,
    );
    expect(tester.takeException(), isNull);
    auth.dispose();
  });
}
