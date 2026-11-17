import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/app/production_workspace.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
import 'package:nw_pad/app/app_theme.dart';
import '../../support/auth_fakes.dart';
import '../../support/production_api_fake.dart';

void main() {
  testWidgets(
    'loaders follow the active list action and preserve loaded cards',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const firstPath = 'styles?page=0&size=10';
      final firstPage = <String, Object?>{
        'items': [
          {'id': 'style-1', 'style_number': 'STYLE-01', 'status': 'READY'},
        ],
        'totalElements': 2,
      };
      final initial = Completer<Map<String, Object?>>();
      final api = ProductionApiFake()..pendingResponses[firstPath] = initial;
      final auth = AuthController(api: api, store: MemorySessionStore());
      await auth.signIn('creator', 'secret');
      await tester.pumpWidget(
        MaterialApp(home: ProductionWorkspace(auth: auth, settings: null)),
      );
      await tester.pump();
      final spinner = find.byType(CircularProgressIndicator);
      expect(spinner, findsOneWidget);
      expect(
        tester.widget<CircularProgressIndicator>(spinner).color,
        AppColors.styleCardAccent,
      );
      expect(find.text('Loading styles…'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(
        tester.getCenter(spinner).dy,
        greaterThan(tester.getBottomLeft(find.byType(TextField)).dy),
      );
      initial.complete(firstPage);
      await tester.pumpAndSettle();
      expect(spinner, findsNothing);

      final refresh = Completer<Map<String, Object?>>();
      api.pendingResponses[firstPath] = refresh;
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pump();
      expect(find.text('STYLE-01'), findsOneWidget);
      expect(
        find.descendant(of: find.byTooltip('Refresh'), matching: spinner),
        findsOneWidget,
      );
      refresh.complete(firstPage);
      await tester.pumpAndSettle();
      expect(spinner, findsNothing);

      final more = Completer<Map<String, Object?>>();
      api.pendingResponses['styles?page=1&size=10'] = more;
      await tester.tap(find.text('Load more'));
      await tester.pump();
      expect(find.text('STYLE-01'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(FilledButton), matching: spinner),
        findsOneWidget,
      );
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      more.complete({
        'items': [
          {'id': 'style-2', 'style_number': 'STYLE-02'},
        ],
        'totalElements': 2,
      });
      await tester.pumpAndSettle();
      expect(find.text('STYLE-02'), findsOneWidget);
      expect(spinner, findsNothing);

      final search = Completer<Map<String, Object?>>();
      api.pendingResponses['styles?page=0&size=10&search=denim'] = search;
      await tester.enterText(find.byType(TextField), 'denim');
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.descendant(of: find.byType(TextField), matching: spinner),
        findsOneWidget,
      );
      expect(
        tester.widget<CircularProgressIndicator>(spinner).color,
        AppColors.styleCardAccent,
      );
      search.complete({'items': [], 'totalElements': 0});
      await tester.pumpAndSettle();
      expect(spinner, findsNothing);
      expect(find.text('No styles match your search.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    },
  );

  testWidgets('search uses the server, retains query for paging and clears', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = ProductionApiFake()
      ..delayedSearch = Completer<Map<String, Object?>>();
    final auth = AuthController(api: api, store: MemorySessionStore());
    await auth.signIn('creator', 'secret');
    await tester.pumpWidget(MaterialApp(home: ProductionWorkspace(auth: auth)));
    await tester.pumpAndSettle();
    expect(find.text('Released 12 Nov 2026'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Released 12 Nov 2026')).dy,
      greaterThan(tester.getTopLeft(find.text('STYLE-01')).dy),
    );
    await tester.enterText(find.byType(TextField), 'slow');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField), ' Denim & blue ');
    await tester.pump(const Duration(milliseconds: 200));
    expect(api.styleRequests.last, contains('search=slow'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(
      api.styleRequests.last,
      'styles?page=0&size=10&search=Denim+%26+blue',
    );
    expect(find.text('FOUND-0'), findsOneWidget);
    api.delayedSearch!.complete({
      'items': [
        {'id': 'old', 'style_number': 'OLD'},
      ],
      'totalElements': 1,
    });
    await tester.pumpAndSettle();
    expect(find.text('OLD'), findsNothing);
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    expect(
      api.styleRequests.last,
      'styles?page=1&size=10&search=Denim+%26+blue',
    );
    expect(find.text('FOUND-0'), findsOneWidget);
    expect(find.text('FOUND-1'), findsOneWidget);
    expect(find.text('Load more'), findsNothing);
    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('No styles match your search.'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(api.styleRequests.last, 'styles?page=0&size=10');
    expect(find.text('STYLE-01'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });

  testWidgets(
    'load more appends styles, retries failures and stops at the end',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = ProductionApiFake()
        ..paginated = true
        ..failNextPage = true;
      final auth = AuthController(api: api, store: MemorySessionStore());
      await auth.signIn('creator', 'secret');
      await tester.pumpWidget(
        MaterialApp(home: ProductionWorkspace(auth: auth)),
      );
      await tester.pumpAndSettle();
      expect(api.styleRequests, ['styles?page=0&size=10']);
      expect(find.text('STYLE-01'), findsOneWidget);
      expect(find.text('STYLE-02'), findsNothing);
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      expect(
        find.text('Unable to load more styles. Please retry.'),
        findsOneWidget,
      );
      expect(find.text('STYLE-01'), findsOneWidget);
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      expect(find.text('STYLE-01'), findsOneWidget);
      expect(find.text('STYLE-02'), findsOneWidget);
      expect(find.text('Load more'), findsNothing);
      expect(api.styleRequests, [
        'styles?page=0&size=10',
        'styles?page=1&size=10',
        'styles?page=1&size=10',
      ]);
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(find.text('STYLE-02'), findsNothing);
      expect(find.text('Load more'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    },
  );

  testWidgets(
    'styles heading scrolls away and content has extra bottom spacing',
    (tester) async {
      tester.view.physicalSize = const Size(360, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = ProductionApiFake()..variedCards = true;
      final auth = AuthController(api: api, store: MemorySessionStore());
      await auth.signIn('creator', 'secret');
      await tester.pumpWidget(
        MaterialApp(home: ProductionWorkspace(auth: auth)),
      );
      await tester.pumpAndSettle();
      expect(find.text('My styles').hitTestable(), findsOneWidget);

      Rect cardSurface(Finder card) => tester.getRect(
        find.descendant(of: card, matching: find.byType(Material)).first,
      );
      final cards = find.byType(Card);
      final gap =
          cardSurface(cards.at(1)).top - cardSurface(cards.first).bottom;
      expect(gap, closeTo(24, 0.01));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -1000));
      await tester.pumpAndSettle();
      expect(find.text('My styles').hitTestable(), findsNothing);
      expect(find.bySemanticsLabel('No Wash').hitTestable(), findsOneWidget);
      final viewport = tester.getRect(find.byType(CustomScrollView));
      expect(
        viewport.bottom - cardSurface(cards.last).bottom,
        closeTo(gap + 16, 0.01),
      );
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    },
  );
}
