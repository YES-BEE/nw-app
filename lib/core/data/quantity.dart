String quantityUnitLabel(String? unit) => switch (unit) {
  'KG' => 'kg',
  'PIECES' => 'pieces',
  _ => 'unit not recorded',
};
String quantityLabel(num? value, String? unit) {
  if (value == null) return 'Not recorded';
  final amount = value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  return '$amount ${quantityUnitLabel(unit)}';
}
