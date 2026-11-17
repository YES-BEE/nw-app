import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AppSettings {
  const AppSettings({this.stylePageSize = 10, this.lotPageSize = 10})
    : assert(stylePageSize > 0 && stylePageSize <= 100),
      assert(lotPageSize > 0 && lotPageSize <= 100);

  final int stylePageSize;
  final int lotPageSize;

  static Future<AppSettings> fromConfiguration() async {
    final defaults = kDebugMode
        ? Map<String, Object?>.from(
            jsonDecode(await rootBundle.loadString('config/development.json'))
                as Map,
          )
        : const <String, Object?>{};
    return AppSettings.fromEnvironment(defaults: defaults);
  }

  factory AppSettings.fromEnvironment({
    Map<String, Object?> defaults = const {},
  }) {
    final raw = const bool.hasEnvironment('STYLE_PAGE_SIZE')
        ? const String.fromEnvironment('STYLE_PAGE_SIZE')
        : defaults['STYLE_PAGE_SIZE'];
    final size = int.tryParse(raw?.toString() ?? '') ?? 10;
    final lotRaw = const bool.hasEnvironment('LOT_PAGE_SIZE')
        ? const String.fromEnvironment('LOT_PAGE_SIZE')
        : defaults['LOT_PAGE_SIZE'];
    final lotSize = int.tryParse(lotRaw?.toString() ?? '') ?? 10;
    return AppSettings(
      stylePageSize: size > 0 && size <= 100 ? size : 10,
      lotPageSize: lotSize > 0 && lotSize <= 100 ? lotSize : 10,
    );
  }
}
