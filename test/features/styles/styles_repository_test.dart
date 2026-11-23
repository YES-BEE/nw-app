import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/features/styles/data/styles_repository.dart';

void main() {
  test(
    'cards reuse details only when the list omits the backend total',
    () async {
      final requests = <String>[];
      final repository = StylesRepository((path) async {
        requests.add(path);
        if (path.startsWith('styles?')) {
          return {
            'items': [
              {
                'id': 'with-total',
                'total_quantity': 1775,
                'lot_count': 20,
                'lot_quantity': 100,
              },
              {'id': 'with-zero', 'total_quantity': 0},
              {'id': 'missing', 'lot_count': 20, 'lot_quantity': 100},
            ],
            'totalElements': 3,
          };
        }
        return {'id': 'missing', 'total_quantity': 1250};
      }, resolveMissingTotals: true);
      final batch = await repository.fetchPage(page: 0, size: 10);
      expect(batch.items.map((style) => style.totalQuantity), [1775, 0, 1250]);
      expect(requests, ['styles?page=0&size=10', 'styles/missing']);
    },
  );

  test('style picker does not fetch totals that it never displays', () async {
    final requests = <String>[];
    final repository = StylesRepository((path) async {
      requests.add(path);
      return {
        'items': [
          {'id': 'style'},
        ],
        'totalElements': 1,
      };
    });
    await repository.fetchPage(page: 0, size: 10);
    expect(requests, ['styles?page=0&size=10']);
  });
}
