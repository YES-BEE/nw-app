import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/features/styles/data/styles_repository.dart';
import 'package:nw_pad/features/styles/presentation/styles_controller.dart';

void main() {
  testWidgets('disposing cancels pending search without starting a request', (
    tester,
  ) async {
    var calls = 0;
    final controller = StylesController(
      repository: StylesRepository((_) async {
        calls++;
        return {'items': [], 'page': 0, 'size': 20, 'totalElements': 0};
      }),
      pageSize: 10,
    );
    controller.searchStyles('denim');
    controller.dispose();
    await tester.pump(const Duration(milliseconds: 500));
    expect(calls, 0);
    expect(tester.takeException(), isNull);
  });

  test('configured page size is used by initial load and next page', () async {
    final paths = <String>[];
    final controller = StylesController(
      repository: StylesRepository((path) async {
        paths.add(path);
        return {
          'items': [
            {
              'id': 'style-${paths.length}',
              'style_number': 'STYLE-01',
              'status': 'RELEASED',
              'total_quantity': 0,
            },
          ],
          'page': 0,
          'size': 20,
          'totalElements': 2,
        };
      }),
      pageSize: 7,
    );
    addTearDown(controller.dispose);
    await controller.refresh();
    await controller.loadMore();
    expect(paths, ['styles?page=0&size=7', 'styles?page=1&size=7']);
    expect(controller.styles.length, 2);
    expect(controller.hasMore, isFalse);
  });
}
