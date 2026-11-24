import 'package:nw_pad/features/lots/domain/lot.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/features/lots/data/lots_repository.dart';
import 'package:nw_pad/features/lots/presentation/lots_controller.dart';

void main() {
  test(
    'Style Configurator filters linked lots and excludes all lots beyond initial READY',
    () async {
      final rows = <Map<String, Object?>>[
        {'id': 'unlinked', 'status': 'READY', 'current_route_sequence': 1},
        {
          'id': 'linked',
          'status': 'READY',
          'current_route_sequence': 1,
          'trolley_id': 'trolley',
        },
        {'id': 'later-ready', 'status': 'READY', 'current_route_sequence': 2},
        {'id': 'missing-sequence', 'status': 'READY'},
        {
          'id': 'missing-sequence-linked',
          'status': 'READY',
          'trolley_id': 'trolley',
        },
        {
          'id': 'null-sequence',
          'status': 'READY',
          'current_route_sequence': null,
        },
        {
          'id': 'null-sequence-linked',
          'status': 'READY',
          'current_route_sequence': null,
          'trolley_id': 'trolley',
        },
        for (final status in [
          'DISPATCHED',
          'AT_STATION',
          'IN_PROCESS',
          'IN_STORAGE',
          'READY_FOR_DISPATCH',
          'AT_QC',
          'COMPLETED',
          'CANCELLED',
        ])
          {'id': status, 'status': status, 'current_route_sequence': 1},
      ];
      final controller = LotsController(
        repository: LotsRepository(
          (_) async => {'items': rows, 'totalElements': rows.length},
        ),
        styleId: 'style',
        styleNumber: 'STYLE',
        initialStageOnly: true,
      );
      addTearDown(controller.dispose);
      await controller.refresh();
      expect(controller.lots.map((lot) => lot.id), ['unlinked']);
      await controller.updateLinkedLot(
        const Lot(
          id: 'unlinked',
          status: 'READY',
          currentRouteSequence: 1,
          trolleyId: 'new-trolley',
        ),
      );
      expect(controller.lots, isEmpty);
      controller.setTrolleyLinked(true);
      expect(controller.lots.map((lot) => lot.id), ['unlinked', 'linked']);
      rows.first['status'] = 'DISPATCHED';
      rows.first['trolley_id'] = null;
      await controller.refresh();
      controller.setTrolleyLinked(false);
      expect(controller.lots, isEmpty);
    },
  );

  test('only linked lots in editable statuses can be delinked', () {
    for (final status in ['READY', 'AT_STATION', 'READY_FOR_DISPATCH']) {
      expect(
        Lot(id: 'lot', status: status, trolleyId: 'trolley').canDelink,
        isTrue,
      );
      expect(Lot(id: 'lot', status: status).canDelink, isFalse);
    }
    for (final status in [
      'DISPATCHED',
      'IN_PROCESS',
      'IN_STORAGE',
      'COMPLETED',
    ]) {
      expect(
        Lot(id: 'lot', status: status, trolleyId: 'trolley').canDelink,
        isFalse,
      );
    }
  });

  test(
    'switching link filters reuses loaded pages and preserves search',
    () async {
      final requests = <Map<String, String>>[];
      final controller = LotsController(
        repository: LotsRepository((path) async {
          final query = Uri.parse(path).queryParameters;
          requests.add(query);
          final linked = query['page'] == '1';
          return {
            'items': [
              {
                'id': '${linked ? 'linked' : 'unlinked'}-${query['page']}',
                if (linked) 'trolley_id': 'trolley-1',
              },
            ],
            'totalElements': 2,
          };
        }),
        styleId: 'style-1',
        styleNumber: 'STYLE-01',
        pageSize: 1,
      )..search = 'denim';
      addTearDown(controller.dispose);

      await controller.refresh();
      controller.setTrolleyLinked(true);
      expect(controller.lots, isEmpty);
      await controller.loadMore();
      expect(controller.lots.map((lot) => lot.id), ['linked-1']);
      controller.setTrolleyLinked(false);
      expect(controller.lots.map((lot) => lot.id), ['unlinked-0']);
      expect(requests.map((query) => query['page']), ['0', '1']);
      expect(requests, everyElement(isNot(contains('trolleyLinked'))));
      expect(requests.map((query) => query['search']), everyElement('denim'));
    },
  );

  test('linking updates visible rows without changing page offsets', () async {
    final remaining = List.generate(5, (i) => {'id': 'lot-$i'});
    final controller = LotsController(
      repository: LotsRepository((path) async {
        final query = Uri.parse(path).queryParameters;
        expect(query['search'], 'denim');
        final page = int.parse(query['page']!);
        return {
          'items': remaining.skip(page * 2).take(2).toList(),
          'totalElements': remaining.length,
        };
      }),
      styleId: 'style-1',
      styleNumber: 'STYLE-01',
      pageSize: 2,
    )..search = 'denim';
    addTearDown(controller.dispose);
    await controller.refresh();
    await controller.updateLinkedLot(
      const Lot(id: 'lot-0', trolleyId: 'trolley'),
    );
    expect(controller.lots.map((lot) => lot.id), ['lot-1']);
    await controller.loadMore();
    expect(controller.hasMore, isTrue);
    await controller.loadMore();
    expect(controller.lots.map((lot) => lot.id), [
      'lot-1',
      'lot-2',
      'lot-3',
      'lot-4',
    ]);
    expect(controller.hasMore, isFalse);
    expect(controller.search, 'denim');
  });

  test('linked rows are hidden without shortening server pagination', () async {
    final controller = LotsController(
      repository: LotsRepository(
        (path) async => {
          'items': [
            if (path.contains('page=0'))
              {'id': 'linked', 'trolley_id': 'trolley-1'}
            else
              {'id': 'unlinked', 'trolley_id': null},
          ],
          'totalElements': 2,
        },
      ),
      styleId: 'style-1',
      styleNumber: 'STYLE-01',
      pageSize: 1,
    );
    addTearDown(controller.dispose);
    await controller.refresh();
    expect(controller.lots, isEmpty);
    expect(controller.hasMore, isTrue);
    await controller.loadMore();
    expect(controller.lots.single.id, 'unlinked');
    expect(controller.hasMore, isFalse);
    controller.updateLinkedLot(
      const Lot(id: 'unlinked', trolleyId: 'trolley-2'),
    );
    expect(controller.lots, isEmpty);
    expect(controller.hasMore, isFalse);
  });

  testWidgets('a late old page cannot replace newer search results', (
    tester,
  ) async {
    final oldPage = Completer<Map<String, Object?>>();
    final controller = LotsController(
      repository: LotsRepository((path) async {
        if (path.contains('search=new')) {
          return {
            'items': [
              {'id': 'new'},
            ],
            'totalElements': 1,
          };
        }
        return oldPage.future;
      }),
      styleId: 'style-1',
      styleNumber: 'STYLE-01',
    );
    addTearDown(controller.dispose);
    final initial = controller.refresh();
    controller.searchLots('new');
    await tester.pump(const Duration(milliseconds: 400));
    oldPage.complete({
      'items': [
        {'id': 'old'},
      ],
      'totalElements': 1,
    });
    await initial;
    expect(controller.lots.single.id, 'new');
    expect(controller.busy, isFalse);
  });

  test(
    'configured lot page size survives a load-more failure and retry',
    () async {
      final paths = <String>[];
      var fail = true;
      final controller = LotsController(
        repository: LotsRepository((path) async {
          paths.add(path);
          if (path.contains('page=1') && fail) {
            fail = false;
            throw Exception('Offline');
          }
          return {
            'items': [
              {'id': path.contains('page=0') ? 'lot-1' : 'lot-2'},
            ],
            'totalElements': 2,
          };
        }),
        styleId: 'style-1',
        styleNumber: 'STYLE-01',
        pageSize: 7,
      );
      addTearDown(controller.dispose);
      await controller.refresh();
      await controller.loadMore();
      expect(controller.lots.single.id, 'lot-1');
      expect(controller.loadMoreError, isNotNull);
      expect(controller.busy, isFalse);
      await controller.loadMore();
      expect(controller.lots.length, 2);
      expect(controller.hasMore, isFalse);
      expect(controller.loadMoreError, isNull);
      expect(paths, [
        'styles/style-1/lots?page=0&size=7',
        'styles/style-1/lots?page=1&size=7',
        'styles/style-1/lots?page=1&size=7',
      ]);
    },
  );

  test('disposing while fetching ignores late page results', () async {
    final firstPage = Completer<Map<String, Object?>>();
    var calls = 0;
    final controller = LotsController(
      repository: LotsRepository((path) {
        calls++;
        expect(path, 'styles/owner-style/lots?page=0&size=10');
        return firstPage.future;
      }),
      styleId: 'owner-style',
      styleNumber: 'STYLE-01',
    );
    var notifications = 0;
    controller.addListener(() => notifications++);
    final loading = controller.refresh();
    controller.dispose();
    firstPage.complete({
      'items': [
        {'id': 'lot-1'},
      ],
      'totalElements': 2,
    });
    await loading;
    expect(calls, 1);
    expect(controller.lots, isEmpty);
    expect(notifications, 1);
  });

  test(
    'refresh errors retain visible lots and a retry clears the error',
    () async {
      var fail = false;
      var empty = false;
      final controller = LotsController(
        repository: LotsRepository((_) async {
          if (fail) throw Exception('Offline');
          return {
            'items': empty
                ? []
                : [
                    {'id': 'lot-1'},
                  ],
            'totalElements': empty ? 0 : 1,
          };
        }),
        styleId: 'style-1',
        styleNumber: 'STYLE-01',
      );
      addTearDown(controller.dispose);
      await controller.refresh();
      fail = true;
      await controller.refresh();
      expect(controller.lots.single.id, 'lot-1');
      expect(controller.busy, isFalse);
      expect(controller.error, isNotNull);
      fail = false;
      empty = true;
      await controller.refresh();
      expect(controller.lots, isEmpty);
      expect(controller.error, isNull);
    },
  );
}
