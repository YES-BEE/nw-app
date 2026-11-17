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
  if (value is num && value.isFinite && value == value.toInt()) {
    return value.toInt();
  }
  throw FormatException('Invalid $key');
}
