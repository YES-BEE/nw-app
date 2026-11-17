typedef LotsReader = Future<Map<String, Object?>> Function(String path);

class LotsBatch {
  const LotsBatch({required this.items, required this.total});
  final List<Map<String, Object?>> items;
  final int total;
}

class LotsRepository {
  const LotsRepository(this._read);
  final LotsReader _read;

  Future<LotsBatch> fetchPage({
    required String styleId,
    required int page,
    required int size,
    String search = '',
  }) async {
    final response = await _read(
      'styles/${Uri.encodeComponent(styleId)}/lots?page=$page&size=$size'
      '${search.isEmpty ? '' : '&search=${Uri.encodeQueryComponent(search)}'}',
    );
    return LotsBatch(
      items: (response['items'] as List)
          .map((item) => Map<String, Object?>.from(item as Map))
          .toList(),
      total: (response['totalElements'] as num).toInt(),
    );
  }
}
