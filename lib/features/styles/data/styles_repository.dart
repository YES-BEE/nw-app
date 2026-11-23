import '../../../core/data/page.dart';
import '../../../core/data/json_fields.dart';
import '../domain/production_style.dart';

typedef StylesReader = Future<Map<String, Object?>> Function(String path);

class StylesRepository {
  const StylesRepository(this._read, {this.resolveMissingTotals = false});
  final StylesReader _read;
  final bool resolveMissingTotals;

  Future<Page<ProductionStyle>> fetchPage({
    required int page,
    required int size,
    String search = '',
  }) async {
    final response = await _read(
      'styles?page=$page&size=$size'
      '${search.isEmpty ? '' : '&search=${Uri.encodeQueryComponent(search)}'}',
    );
    final batch = Page.fromJson(response, ProductionStyle.fromJson);
    if (!resolveMissingTotals) return batch;
    final styles = List<ProductionStyle>.of(batch.items);
    var next = 0;
    // Older list responses omit totals. Reuse the existing detail API, with a
    // bounded number of concurrent reads, and keep valid zero totals intact.
    Future<void> fetchMissingTotals() async {
      while (next < styles.length) {
        final index = next++;
        final style = styles[index];
        if (style.totalQuantity != null) continue;
        final details = await _read('styles/${Uri.encodeComponent(style.id)}');
        if (jsonId(details) != style.id) {
          throw const FormatException('Unexpected style detail response');
        }
        styles[index] = style.withTotalQuantity(
          jsonInt(details, 'total_quantity'),
        );
      }
    }

    await Future.wait(
      List.generate(
        styles.length < 3 ? styles.length : 3,
        (_) => fetchMissingTotals(),
      ),
    );
    return Page(items: List.unmodifiable(styles), total: batch.total);
  }
}
