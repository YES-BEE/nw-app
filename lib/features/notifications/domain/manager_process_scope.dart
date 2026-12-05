import '../../../core/data/json_fields.dart';

/// Current on-shift assignments from /auth/me, never inferred from a notification.
class ManagerProcessScope {
  const ManagerProcessScope(this.processesByStation);
  final Map<String, Set<String>> processesByStation;
  String get fingerprint {
    final stations = processesByStation.keys.toList()..sort();
    return stations
        .map((station) {
          final processes = processesByStation[station]!.toList()..sort();
          return '$station:${processes.join(',')}';
        })
        .join(';');
  }

  factory ManagerProcessScope.fromJson(Map<String, Object?> json) {
    final rows = json['processAssignments'];
    if (rows is! List) {
      throw const FormatException('Invalid process assignments');
    }
    final scope = <String, Set<String>>{};
    for (final row in rows) {
      if (row is! Map<String, Object?>) {
        throw const FormatException('Invalid process assignment');
      }
      final active = jsonBool(row, 'activeOnShift');
      final processActive = jsonBool(row, 'processActive');
      final stationActive = jsonBool(row, 'stationActive');
      if (!active || !processActive || !stationActive) {
        continue;
      }
      final process = jsonString(row, 'processId');
      final station = jsonString(row, 'stationId');
      if (process == null ||
          station == null ||
          process.isEmpty ||
          station.isEmpty) {
        throw const FormatException('Invalid assignment identity');
      }
      (scope[station] ??= <String>{}).add(process);
    }
    return ManagerProcessScope(
      Map.unmodifiable(
        scope.map(
          (key, value) => MapEntry(key, Set<String>.unmodifiable(value)),
        ),
      ),
    );
  }
}
