import '../../../core/data/page.dart';
import '../domain/production_style.dart';

typedef StylesReader = Future<Map<String, Object?>> Function(String path);

class StylesRepository {
  const StylesRepository(this._read);
  final StylesReader _read;

  Future<Page<ProductionStyle>> fetchPage({
    required int page,
    required int size,
    String search = '',
  }) async {
    final response = await _read(
      'styles?page=$page&size=$size'
      '${search.isEmpty ? '' : '&search=${Uri.encodeQueryComponent(search)}'}',
    );
    return Page.fromJson(response, ProductionStyle.fromJson);
  }
}
