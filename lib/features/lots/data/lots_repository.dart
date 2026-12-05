import '../../../core/data/page.dart';
import '../domain/lot.dart';
import 'lot_location_resolver.dart';

typedef LotsReader = Future<Map<String, Object?>> Function(String path);

class LotsRepository {
  const LotsRepository(this._read);
  final LotsReader _read;

  Future<Page<Lot>> fetchPage({
    required String styleId,
    required int page,
    required int size,
    String search = '',
    String? status,
  }) async {
    final response = await _read(
      'styles/${Uri.encodeComponent(styleId)}/lots?page=$page&size=$size'
      '${search.isEmpty ? '' : '&search=${Uri.encodeQueryComponent(search)}'}'
      '${status == null ? '' : '&status=${Uri.encodeQueryComponent(status)}'}',
    );
    final batch = Page.fromJson(response, (row) => row);
    final resolver = LotLocationResolver(_read);
    final lots = List<Lot?>.filled(batch.items.length, null);
    var next = 0;
    Future<void> resolveLocations() async {
      while (next < batch.items.length) {
        final index = next++;
        final row = batch.items[index];
        final lot = Lot.fromJson(row);
        final location = lot.linked
            ? <String, Object?>{
                'current_location_type': 'TROLLEY',
                'current_location_id': lot.trolleyId,
                'trolley_code': lot.trolleyCode,
              }
            : row;
        lots[index] = lot.withLocationName(await resolver.resolve(location));
      }
    }

    await Future.wait(
      List.generate(
        lots.length < 3 ? lots.length : 3,
        (_) => resolveLocations(),
      ),
    );
    return Page(items: List.unmodifiable(lots.cast<Lot>()), total: batch.total);
  }
}
