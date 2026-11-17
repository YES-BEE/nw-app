import '../../../core/data/json_fields.dart';

class ProductionStyle {
  const ProductionStyle({
    required this.id,
    this.number = '—',
    this.description = '',
    this.status = '',
    this.releasedAt,
    this.hasReleaseDate = false,
    this.lotCount,
    this.quantityPerLot,
  });

  final String id;
  final String number;
  final String description;
  final String status;
  final DateTime? releasedAt;
  final bool hasReleaseDate;
  final int? lotCount;
  final int? quantityPerLot;

  factory ProductionStyle.fromJson(Map<String, Object?> json) =>
      ProductionStyle(
        id: jsonId(json),
        number: jsonString(json, 'style_number') ?? '—',
        description: (jsonString(json, 'description') ?? '').trim(),
        status: jsonString(json, 'status') ?? '',
        releasedAt: DateTime.tryParse(jsonString(json, 'released_at') ?? ''),
        hasReleaseDate: json['released_at'] != null,
        lotCount: jsonInt(json, 'lot_count'),
        quantityPerLot: jsonInt(json, 'lot_quantity'),
      );
}
