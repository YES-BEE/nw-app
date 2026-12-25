import '../../support/test_app.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/app/production_workspace.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';
import 'package:nw_pad/app/app_theme.dart';
import 'package:nw_pad/features/lots/presentation/widgets/lot_location_field.dart';
import 'package:nw_pad/features/lots/presentation/widgets/lot_list_item.dart';

import '../../support/auth_fakes.dart';
import '../../support/production_api_fake.dart';

void main() {
  testWidgets('preparation users can open the cancelled filter for their style', (
    tester,
  ) async {
    final api = ProductionApiFake();
    api.pendingResponses['styles/style-1/lots?page=0&size=10&status=CANCELLED'] =
        Completer<Map<String, Object?>>()..complete({
          'items': [
            {
              'id': 'cancelled',
              'lot_number': 'CANCELLED-STYLE-LOT',
              'status': 'CANCELLED',
              'current_route_sequence': 3,
              'preparation_stage': false,
              'current_location_type': 'PROCESS_AREA',
              'cancellation_reason': 'Order withdrawn',
            },
          ],
          'page': 0,
          'size': 10,
          'totalElements': 1,
        });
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
    await tester.tap(find.widgetWithText(ChoiceChip, 'Cancelled'));
    await tester.pumpAndSettle();
    expect(find.text('CANCELLED-STYLE-LOT'), findsOneWidget);
    expect(find.textContaining('Order withdrawn'), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, 'Link trolley & dispatch'),
      findsNothing,
    );
    expect(
      api.resourceRequests,
      contains('styles/style-1/lots?page=0&size=10&status=CANCELLED'),
    );
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });
  testWidgets(
    'paging continues when the first page contains only linked lots',
    (tester) async {
      final api = ProductionApiFake()..paginateLots = true;
      api.pendingResponses['styles/style-1/lots?page=0&size=10&status=READY'] =
          Completer<Map<String, Object?>>()..complete({
            'items': [
              {
                'id': 'linked',
                'lot_number': 'LINKED-LOT',
                'current_location_type': 'TROLLEY',
                'current_route_sequence': 1,
                'status': 'DISPATCHED',
                'trolley_id': 'trolley',
                'trolley_code': 'Trolley 01',
              },
            ],
            'page': 0,
            'size': 20,
            'totalElements': 2,
          });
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
      await tester.tap(find.text('View lots'));
      await tester.pumpAndSettle();
      expect(find.text('LINKED-LOT'), findsNothing);
      expect(find.text('LOT-02'), findsOneWidget);
      expect(
        find.text('No unlinked lots available for this style.'),
        findsNothing,
      );
      expect(api.resourceRequests.where((path) => path.contains('/lots')), [
        'styles/style-1/lots?page=0&size=10&status=READY',
        'styles/style-1/lots?page=1&size=10&status=READY',
      ]);
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
    },
  );

  testWidgets('lot search uses the selected style, pages results and clears', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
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
    expect(find.text('Search lots'), findsOneWidget);
    final gate = Completer<Map<String, Object?>>();
    const searchPath =
        'styles/style-1/lots?page=0&size=10&search=denim+%26+blue&status=READY';
    api.pendingResponses[searchPath] = gate;
    await tester.enterText(find.byType(TextField), ' denim & blue ');
    await tester.pump(const Duration(milliseconds: 400));
    expect(api.resourceRequests.last, searchPath);
    expect(
      find.descendant(
        of: find.byType(TextField),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byTooltip('Refresh'),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsNothing,
    );
    gate.complete({
      'items': [
        {
          'id': 'match-0',
          'lot_number': 'MATCH-0',
          'current_route_sequence': 1,
          'status': 'READY',
          'current_location_type': 'STORAGE',
          'storage_unit_code': 'SU-001',
        },
      ],
      'page': 0,
      'size': 20,
      'totalElements': 2,
    });
    await tester.pumpAndSettle();
    expect(find.text('MATCH-0'), findsOneWidget);
    expect(find.text('Current location'), findsNWidgets(2));
    expect(find.text('Storage Unit SU-001'), findsNWidgets(2));
    expect(find.text('Trolley: Not linked'), findsNothing);

    expect(
      api.resourceRequests.last,
      'styles/style-1/lots?page=1&size=10&search=denim+%26+blue&status=READY',
    );
    expect(find.text('MATCH-0'), findsOneWidget);
    expect(find.text('MATCH-1'), findsOneWidget);
    expect(find.text('Load more'), findsNothing);
    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('No unlinked lots match your search.'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(
      api.resourceRequests.last,
      'styles/style-1/lots?page=0&size=10&status=READY',
    );
    expect(find.text('LOT-01'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });

  testWidgets('style cards and lot list adapt to large text', (tester) async {
    tester.view.physicalSize = const Size(360, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = ProductionApiFake()..variedCards = true;
    final auth = AuthController(api: api, store: MemorySessionStore());
    await auth.signIn('creator', 'secret');
    await tester.pumpWidget(
      TestApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: ProductionWorkspace(
          client: AuthenticatedApiClient(transport: api, session: auth),
          auth: auth,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final cards = find.byType(Card);
    expect(cards, findsNWidgets(2));
    final cardHeight = tester.getSize(cards.first).height;
    Rect cardSurface(Finder card) => tester.getRect(
      find.descendant(of: card, matching: find.byType(Material)).first,
    );
    final styleGap =
        cardSurface(cards.at(1)).top - cardSurface(cards.first).bottom;
    for (var index = 0; index < 2; index++) {
      expect(
        tester.widget<Card>(cards.at(index)).color,
        AppColors.styleCardSurface,
      );
      expect(tester.getSize(cards.at(index)).height, closeTo(cardHeight, 0.01));
    }
    await tester.tap(find.text('STYLE-01'));
    await tester.pumpAndSettle();
    expect(cards, findsNWidgets(2));
    expect(
      cardSurface(cards.at(1)).top - cardSurface(cards.first).bottom,
      closeTo(styleGap, 0.01),
    );
    expect(styleGap, 24);
    for (var index = 0; index < 2; index++) {
      expect(tester.widget<Card>(cards.at(index)).color, AppColors.paper);
    }
    expect(find.text('LOT-01'), findsOneWidget);
    expect(find.text('LOT-02'), findsNothing);
    expect(find.text('LOT-03'), findsOneWidget);
    expect(find.text('Trolley: T-02'), findsNothing);
    await tester.tap(find.text('Linked'));
    await tester.pumpAndSettle();
    expect(find.text('Trolley: T-02'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(LotLocationField),
        matching: find.text('T-02'),
      ),
      findsOneWidget,
    );
    expect(find.text('T-02'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(LotListItem),
        matching: find.text('Linked'),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });

  testWidgets('view lots pages on demand and link buttons perform no action', (
    tester,
  ) async {
    final api = ProductionApiFake()..paginateLots = true;
    final auth = AuthController(api: api, store: MemorySessionStore());
    await auth.signIn('creator', 'secret');
    expect(auth.isStyleConfigurator, isTrue);
    await tester.pumpWidget(
      TestApp(
        home: ProductionWorkspace(
          client: AuthenticatedApiClient(transport: api, session: auth),
          auth: auth,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Scan NFC'), findsNothing);
    expect(find.text('LOT-01'), findsNothing);
    expect(find.byIcon(Icons.style_outlined), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    expect(find.text('1775 kg'), findsOneWidget);
    expect(find.text('Total quantity'), findsOneWidget);
    expect(find.text('Qty per lot'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Planned lots')).dy,
      greaterThan(tester.getBottomLeft(find.text('STYLE-01')).dy),
    );
    expect(
      find.descendant(
        of: find.byType(Card),
        matching: find.byType(LinearProgressIndicator),
      ),
      findsNothing,
    );
    await tester.tap(find.text('View lots').first);
    await tester.pumpAndSettle();
    expect(find.text('LOT-01'), findsOneWidget);
    expect(find.text('Trolley: Not linked'), findsNothing);
    expect(find.text('Process Area'), findsOneWidget);
    expect(find.byType(LotLocationField), findsNWidgets(2));

    expect(find.text('LOT-02'), findsOneWidget);
    expect(find.text('100 kg'), findsOneWidget);
    expect(find.text('50 kg'), findsOneWidget);
    expect(find.text('Ready'), findsNWidgets(2));
    expect(api.resourceRequests.where((path) => path.contains('/lots')), [
      'styles/style-1/lots?page=0&size=10&status=READY',
      'styles/style-1/lots?page=1&size=10&status=READY',
    ]);
    final requestCount = api.resourceRequests.length;
    final linkButton = find
        .widgetWithText(FilledButton, 'Link trolley & dispatch')
        .first;
    expect(tester.widget<FilledButton>(linkButton).onPressed, isNull);
    await tester.tap(find.text('Link trolley & dispatch').first);
    await tester.pumpAndSettle();
    expect(api.resourceRequests.length, requestCount);
    expect(find.byType(SimpleDialog), findsNothing);
    await tester.tap(find.byTooltip('Back to styles'));
    await tester.pumpAndSettle();
    expect(find.text('STYLE-01'), findsOneWidget);
    expect(find.text('LOT-01'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
  });
}
