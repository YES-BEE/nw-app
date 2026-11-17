typedef StylesReader = Future<Map<String, Object?>> Function(String path);

class StylesBatch {
  const StylesBatch({required this.items, required this.total});
  final List<Map<String, Object?>> items;
  final int total;
}

class StylesRepository {
  const StylesRepository(this._read);
  final StylesReader _read;

  Future<StylesBatch> fetchPage({
    required int page,
    required int size,
    String search = '',
  }) async {
    final response = await _read(
      'styles?page=$page&size=$size'
      '${search.isEmpty ? '' : '&search=${Uri.encodeQueryComponent(search)}'}',
    );
    return StylesBatch(
      items: (response['items'] as List)
          .map((item) => Map<String, Object?>.from(item as Map))
          .toList(),
      total: (response['totalElements'] as num).toInt(),
    );
  }
}
