class Page<T> {
  const Page({required this.items, required this.total});
  final List<T> items;
  final int total;

  factory Page.fromJson(
    Map<String, Object?> json,
    T Function(Map<String, Object?>) decode,
  ) {
    final items = json['items'];
    final total = json['totalElements'];
    if (items is! List ||
        total is! num ||
        !total.isFinite ||
        total < 0 ||
        total != total.toInt()) {
      throw const FormatException('Invalid page response');
    }
    return Page(
      items: List.unmodifiable(
        items.map((Object? item) {
          if (item is! Map || item.keys.any((Object? key) => key is! String)) {
            throw const FormatException('Invalid page item');
          }
          return decode(Map<String, Object?>.from(item));
        }),
      ),
      total: total.toInt(),
    );
  }
}
