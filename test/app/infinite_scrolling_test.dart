import '../support/test_app.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/app/production_workspace.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
import 'package:nw_pad/features/lots/presentation/lots_page.dart';

import '../support/auth_fakes.dart';
import '../support/production_api_fake.dart';

class InfiniteApi extends ProductionApiFake {
  Completer<Map<String, Object?>>? nextStyles;
  bool failNextLots = false;

  Map<String, Object?> stylesPage(int page) => {
    'items': List.generate(page == 2 ? 1 : 10, (offset) {
      final index = page * 10 + offset;
      return {
        'id': 'style-$index',
        'style_number': 'STYLE-$index',
        'status': 'READY',
        'lot_count': 11,
        'lot_quantity': 100,
        'total_quantity': 1100,
      };
    }),
    'page': 0,
    'size': 20,
    'totalElements': 21,
  };

  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    expect(method, 'GET');
    final uri = Uri.parse(path);
    final page = int.parse(uri.queryParameters['page']!);
    expect(uri.queryParameters['size'], '10');
    resourceRequests.add(path);
    if (uri.path == 'styles') {
      styleRequests.add(path);
      if (page == 1 && nextStyles != null) return nextStyles!.future;
      return stylesPage(page);
    }
    expect(uri.path, 'styles/style-0/lots');
    if (page == 1 && failNextLots) {
      failNextLots = false;
      throw Exception('Offline');
    }
    return {
      'items': List.generate(
        page == 0 ? 10 : 1,
        (offset) => {
          'id': 'lot-${page * 10 + offset}',
          'lot_number': 'LOT-${page * 10 + offset}',
          'current_location_type': 'PROCESS_AREA',
          'current_route_sequence': 1,
          'status': 'READY',
          'quantity': 100,
        },
      ),
      'page': 0,
      'size': 20,
      'totalElements': 11,
    };
  }
}

Future<void> reachEnd(WidgetTester tester) async {
  final scroll = tester.widget<CustomScrollView>(find.byType(CustomScrollView));
  scroll.controller!.jumpTo(scroll.controller!.position.maxScrollExtent);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('scroll-to-top appears and returns both listings to the start', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = InfiniteApi();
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
    expect(find.byTooltip('Scroll to top'), findsNothing);
    await reachEnd(tester);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Scroll to top'), findsOneWidget);
    await tester.tap(find.byTooltip('Scroll to top'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CustomScrollView>(find.byType(CustomScrollView))
          .controller!
          .offset,
      0,
    );
    expect(find.byTooltip('Scroll to top'), findsNothing);
    expect(find.text('My styles').hitTestable(), findsOneWidget);
    await tester.tap(find.text('View lots').first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Scroll to top'), findsNothing);
    await reachEnd(tester);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Scroll to top'), findsOneWidget);
    await tester.tap(find.byTooltip('Scroll to top'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CustomScrollView>(find.byType(CustomScrollView))
          .controller!
          .offset,
      0,
    );
    expect(find.byTooltip('Scroll to top'), findsNothing);
    expect(find.text('STYLE-0 lots').hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });

  testWidgets(
    'scrolling styles loads one page at a time and stops at the end',
    (tester) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final gate = Completer<Map<String, Object?>>();
      final api = InfiniteApi()..nextStyles = gate;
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
      expect(api.styleRequests, ['styles?page=0&size=10']);
      expect(find.text('Load more'), findsNothing);
      await reachEnd(tester);
      expect(api.styleRequests.last, 'styles?page=1&size=10');
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await reachEnd(tester);
      expect(api.styleRequests.length, 2);
      gate.complete(api.stylesPage(1));
      await tester.pumpAndSettle();
      expect(api.styleRequests.length, 2);
      await reachEnd(tester);
      await tester.pumpAndSettle();
      expect(api.styleRequests.last, 'styles?page=2&size=10');
      await reachEnd(tester);
      await tester.pumpAndSettle();
      expect(api.styleRequests.length, 3);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    },
  );

  testWidgets(
    'lot paging retains cards on failure and waits for explicit retry',
    (tester) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = InfiniteApi()..failNextLots = true;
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
      final lots = tester.widget<LotsPage>(find.byType(LotsPage)).controller;
      expect(lots.lots.length, 10);
      await reachEnd(tester);
      await tester.pumpAndSettle();
      expect(
        find.text('Unable to load more lots. Please retry.'),
        findsOneWidget,
      );
      expect(lots.lots.length, 10);
      final requestCount = api.resourceRequests.length;
      await reachEnd(tester);
      await tester.pumpAndSettle();
      expect(api.resourceRequests.length, requestCount);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(lots.lots.length, 11);
      expect(lots.hasMore, isFalse);
      expect(api.styleRequests.length, 1);
      expect(api.resourceRequests.where((path) => path.contains('/lots')), [
        'styles/style-0/lots?page=0&size=10&status=READY',
        'styles/style-0/lots?page=1&size=10&status=READY',
        'styles/style-0/lots?page=1&size=10&status=READY',
      ]);
      expect(find.text('Retry'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    },
  );
}
