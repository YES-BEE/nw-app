class Page<T> {
  const Page({required this.items, required this.total, this.sourceCount});
  final List<T> items;
  final int total;

  /// Records consumed before client-side filtering, for correct next-page checks.
  final int? sourceCount;
  int get loadedCount => sourceCount ?? items.length;

  factory Page.fromJson(
    Map<String, Object?> json,
    T Function(Map<String, Object?>) decode,
  ) {
    final items = json['items'];
    final total = json['totalElements'];
    if (items is! List ||
        total is! int ||
        total < 0 ||
        json['page'] is! int ||
        (json['page'] as int) < 0 ||
        json['size'] is! int ||
        (json['size'] as int) < 1 ||
        items.length > (json['size'] as int) ||
        items.length > total) {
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
      total: total,
    );
  }
}
