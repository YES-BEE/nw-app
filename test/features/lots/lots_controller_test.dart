import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/features/lots/data/lots_repository.dart';
import 'package:nw_pad/features/lots/presentation/lots_controller.dart';

void main() {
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
    expect(controller.lots.single['id'], 'new');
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
      expect(controller.lots.single['id'], 'lot-1');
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
      expect(controller.lots.single['id'], 'lot-1');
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
