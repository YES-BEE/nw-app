import 'dart:convert';
import '../../../core/data/json_fields.dart';
import '../../lots/domain/process_execution.dart';
import 'notification_route.dart';

class AppNotification {
  const AppNotification({
    required this.id,
    this.lotStatus,
    this.trolleyId,
    this.locationType,
    this.locationName,
    this.locationId,
    this.createdAt,
    this.visitId,
    this.lotId,
    this.lotNumber,
    this.styleNumber,
    this.station,
    this.stationId,
    this.stationName,
    this.styleId,
    this.quantity,
    this.trolleyCode,
    this.routeSequence,
    this.lotCreatedAt,
    this.completedAt,
    this.version,
    this.progressPercent,
    this.completedRouteSteps,
    this.totalRouteSteps,
    this.currentProcess = const NotificationProcess(),
    this.nextProcess = const NotificationProcess(),
    this.currentStep = const NotificationStep(),
    this.nextStep = const NotificationStep(),
    this.processes = const [],
    this.snapshotIsCurrent = false,
  });

  final String id;
  final String? lotStatus;
  final String? trolleyId;
  final String? locationType;
  final String? locationName;
  final String? locationId;
  final String? stationId;
  final String? stationName;
  final String? styleId;
  final num? quantity;
  final String? trolleyCode;
  final int? routeSequence;
  final DateTime? lotCreatedAt;
  final DateTime? completedAt;
  final int? version;
  final double? progressPercent;
  final int? completedRouteSteps;
  final int? totalRouteSteps;
  final NotificationProcess currentProcess;
  final NotificationProcess nextProcess;
  final NotificationStep currentStep;
  final NotificationStep nextStep;

  /// Fresh executions belonging to this manager at this visit, after scope checks.
  final List<ProcessExecution> processes;
  final bool snapshotIsCurrent;
  bool get working =>
      hasLotContext &&
      const {
        'AT_STATION',
        'IN_PROCESS',
        'IN_STORAGE',
        'AT_QC',
      }.contains(lotStatus);
  final DateTime? createdAt;
  final String? visitId;
  final String? lotId;
  final String? lotNumber;
  final String? styleNumber;
  final String? station;
  bool get incoming => lotStatus == 'DISPATCHED' && hasLotContext;
  bool get readyForDispatch =>
      lotStatus == 'READY_FOR_DISPATCH' && hasLotContext;
  bool get hasLotContext =>
      visitId != null &&
      visitId!.isNotEmpty &&
      lotId != null &&
      lotId!.isNotEmpty &&
      lotNumber != null &&
      lotNumber!.isNotEmpty &&
      station != null &&
      station!.isNotEmpty;

  AppNotification withLotStatus(
    String status, {
    String? trolleyId,
    String? locationType,
    String? locationName,
    String? locationId,
    String? trolleyCode,
    num? quantity,
    List<ProcessExecution>? processes,
    bool snapshotIsCurrent = false,
  }) => AppNotification(
    id: id,
    lotStatus: status,
    trolleyId: trolleyId,
    locationType: locationType,
    locationName: locationName,
    locationId: locationId,
    createdAt: createdAt,
    visitId: visitId,
    lotId: lotId,
    lotNumber: lotNumber,
    styleNumber: styleNumber,
    station: station,
    stationId: stationId,
    stationName: stationName,
    styleId: styleId,
    quantity: quantity,
    trolleyCode: trolleyCode,
    routeSequence: routeSequence,
    lotCreatedAt: lotCreatedAt,
    completedAt: completedAt,
    version: version,
    progressPercent: progressPercent,
    completedRouteSteps: completedRouteSteps,
    totalRouteSteps: totalRouteSteps,
    currentProcess: currentProcess,
    nextProcess: nextProcess,
    currentStep: currentStep,
    nextStep: nextStep,
    processes: processes ?? this.processes,
    snapshotIsCurrent: snapshotIsCurrent,
  );

  factory AppNotification.fromJson(Map<String, Object?> row) {
    final raw = row['payload'];
    final encoded = raw is Map && raw['type'] == 'jsonb' ? raw['value'] : raw;
    final decoded = encoded is String ? jsonDecode(encoded) : encoded;
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Invalid notification payload');
    }
    String? field(String key) => jsonString(decoded, key);
    num? number(String key) {
      final value = decoded[key];
      if (value == null) return null;
      if (value is num && value.isFinite) return value;
      throw FormatException('Invalid $key');
    }

    DateTime? date(String key) {
      final value = field(key);
      if (value == null) return null;
      final parsed = DateTime.tryParse(value);
      if (parsed == null) throw FormatException('Invalid $key');
      return parsed;
    }

    return AppNotification(
      id: jsonId(row),
      createdAt: DateTime.tryParse(jsonString(row, 'created_at') ?? ''),
      visitId: field('visitId'),
      lotId: field('lotId'),
      lotNumber: field('lotNumber'),
      styleNumber: field('styleNumber'),
      station: field('destinationStation'),
      stationId: field('destinationStationId'),
      stationName: field('destinationStationName'),
      lotStatus: field('lotStatus'),
      trolleyId: field('trolleyId'),
      trolleyCode: field('trolleyCode'),
      locationType: field('currentLocationType'),
      locationId: field('currentLocationId'),
      styleId: field('styleId'),
      quantity: number('quantity'),
      routeSequence: jsonInt(decoded, 'routeSequence'),
      lotCreatedAt: date('createdAt'),
      completedAt: date('completedAt'),
      version: jsonInt(decoded, 'version'),
      progressPercent: number('progressPercent')?.toDouble(),
      completedRouteSteps: jsonInt(decoded, 'completedRouteSteps'),
      totalRouteSteps: jsonInt(decoded, 'totalRouteSteps'),
      currentProcess: NotificationProcess.fromJson(decoded, 'current'),
      nextProcess: NotificationProcess.fromJson(decoded, 'next'),
      currentStep: NotificationStep.fromJson(decoded, 'current'),
      nextStep: NotificationStep.fromJson(decoded, 'next'),
    );
  }
}
