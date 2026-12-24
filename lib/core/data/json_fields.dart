String jsonId(Map<String, Object?> json) {
  final value = json['id'];
  if (value is! String || value.trim().isEmpty) {
    throw const FormatException('Missing resource id');
  }
  return value;
}

String? jsonString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null || value is String) return value as String?;
  throw FormatException('Invalid $key');
}

int? jsonInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is int) return value;
  throw FormatException('Invalid $key');
}

String jsonRequiredString(Map<String, Object?> json, String key) {
  final value = jsonString(json, key);
  if (value == null || value.trim().isEmpty) {
    throw FormatException('Missing $key');
  }
  return value;
}

bool jsonBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! bool) throw FormatException('Invalid $key');
  return value;
}

DateTime? jsonDate(Map<String, Object?> json, String key) {
  final value = jsonString(json, key);
  if (value == null) return null;
  final parsed = DateTime.tryParse(value);
  if (parsed == null) throw FormatException('Invalid $key');
  return parsed;
}

num? jsonNumber(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is num && value.isFinite) return value;
  throw FormatException('Invalid $key');
}

String? jsonQuantityUnit(Map<String, Object?> json, String key) {
  final value = jsonString(json, key);
  if (value == null || value == 'KG' || value == 'PIECES') return value;
  throw FormatException('Invalid $key');
}
