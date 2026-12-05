import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/features/styles/data/styles_repository.dart';

void main() {
  test(
    'cards use listing totals without requesting individual style details',
    () async {
      final requests = <String>[];
      final repository = StylesRepository((path) async {
        requests.add(path);
        expect(path, 'styles?page=0&size=10');
        return {
          'items': [
            {
              'id': 'with-total',
              'style_number': 'STYLE-01',
              'status': 'RELEASED',
              'total_quantity': 1775,
              'lot_count': 20,
              'lot_quantity': 100,
            },
            {
              'id': 'with-zero',
              'style_number': 'STYLE-02',
              'status': 'RELEASED',
              'total_quantity': 0,
            },
          ],
          'page': 0,
          'size': 20,
          'totalElements': 2,
        };
      });
      final batch = await repository.fetchPage(page: 0, size: 10);
      expect(batch.items.map((style) => style.totalQuantity), [1775, 0]);
      expect(requests, ['styles?page=0&size=10']);
    },
  );

  test('style picker does not fetch totals that it never displays', () async {
    final requests = <String>[];
    final repository = StylesRepository((path) async {
      requests.add(path);
      return {
        'items': [
          {
            'id': 'style',
            'style_number': 'STYLE-01',
            'status': 'RELEASED',
            'total_quantity': 0,
          },
        ],
        'page': 0,
        'size': 20,
        'totalElements': 1,
      };
    });
    await repository.fetchPage(page: 0, size: 10);
    expect(requests, ['styles?page=0&size=10']);
  });
}
