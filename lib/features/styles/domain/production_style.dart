import '../../../core/data/json_fields.dart';

class ProductionStyle {
  const ProductionStyle({
    required this.id,
    this.number = '—',
    this.description,
    this.status = '',
    this.releasedAt,
    this.hasReleaseDate = false,
    this.lotCount,
    this.totalQuantity,
  });

  final String id;
  final String number;
  final String? description;
  final String status;
  final DateTime? releasedAt;
  final bool hasReleaseDate;
  final int? lotCount;
  final int? totalQuantity;

  factory ProductionStyle.fromJson(Map<String, Object?> json) =>
      ProductionStyle(
        id: jsonId(json),
        number: jsonRequiredString(json, 'style_number'),
        description: jsonString(json, 'description')?.trim(),
        status: jsonRequiredString(json, 'status'),
        releasedAt: jsonDate(json, 'released_at'),
        hasReleaseDate: json['released_at'] != null,
        lotCount: jsonInt(json, 'lot_count'),
        totalQuantity: jsonRequiredInt(json, 'total_quantity'),
      );
}
