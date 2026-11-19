import '../../../core/data/page.dart';
import '../domain/lot.dart';

typedef LotsReader = Future<Map<String, Object?>> Function(String path);

class LotsRepository {
  const LotsRepository(this._read);
  final LotsReader _read;

  Future<Page<Lot>> fetchPage({
    required String styleId,
    required int page,
    required int size,
    String search = '',
    bool trolleyLinked = false,
  }) async {
    final response = await _read(
      'styles/${Uri.encodeComponent(styleId)}/lots?page=$page&size=$size&trolleyLinked=$trolleyLinked'
      '${search.isEmpty ? '' : '&search=${Uri.encodeQueryComponent(search)}'}',
    );
    return Page.fromJson(response, Lot.fromJson);
  }
}
