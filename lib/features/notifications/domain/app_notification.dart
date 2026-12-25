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
    this.quantityUnit,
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
    this.processExecutions = const [],
    this.currentMachineId,
    this.currentMachineName,
    this.storageUnitCode,
    this.cancellationReason,
  });

  final String id;
  final String? lotStatus;
  final String? trolleyId;
  final String? locationType;
  final String? locationName;
  final String? locationId;
  final String? currentMachineId;
  final String? currentMachineName;
  final String? storageUnitCode;
  final String? cancellationReason;
  bool get cancelled => lotStatus == 'CANCELLED' && hasLotContext;
  final String? stationId;
  final String? stationName;
  final String? styleId;
  final num? quantity;
  final String? quantityUnit;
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

  /// Use the backend current execution while working, or the last completed
  /// owned execution when all work is finished and the lot awaits dispatch.
  ProcessExecution? get processingTimeExecution {
    if (currentProcess.executionId != null) {
      for (final execution in processes) {
        if (execution.id == currentProcess.executionId) return execution;
      }
      return null;
    }
    if (lotStatus != 'READY_FOR_DISPATCH' && lotStatus != 'COMPLETED') {
      return null;
    }
    ProcessExecution? latest;
    for (final execution in processes) {
      final completed = execution.completedAt;
      if (execution.status == 'COMPLETED' &&
          completed != null &&
          (latest == null || completed.isAfter(latest.completedAt!))) {
        latest = execution;
      }
    }
    return latest;
  }

  final NotificationStep currentStep;
  final NotificationStep nextStep;
  bool get hasNextProcess =>
      nextStep.id != null ||
      nextProcess.id != null ||
      nextProcess.executionId != null ||
      nextProcess.name != null;

  /// Live executions in the notification, before on-shift ownership filtering.
  final List<ProcessExecution> processExecutions;

  /// Executions belonging to this on-shift manager after scope checks.
  final List<ProcessExecution> processes;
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

  AppNotification withWorkContext({
    String? locationName,
    required List<ProcessExecution> processes,
  }) => AppNotification(
    id: id,
    lotStatus: lotStatus,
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
    quantityUnit: quantityUnit,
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
    processes: processes,
    processExecutions: processExecutions,
    currentMachineId: currentMachineId,
    currentMachineName: currentMachineName,
    storageUnitCode: storageUnitCode,
    cancellationReason: cancellationReason,
  );

  factory AppNotification.fromJson(Map<String, Object?> row) {
    final decoded = row['payload'];
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Invalid notification payload');
    }
    final executions = decoded['processExecutions'];
    if (executions is! List) {
      throw const FormatException('Invalid processExecutions');
    }
    final processExecutions = List<ProcessExecution>.unmodifiable(
      executions.map((Object? row) {
        if (row is! Map<String, Object?>) {
          throw const FormatException('Invalid process execution');
        }
        return ProcessExecution.fromJson(row);
      }),
    );
    String? field(String key) => jsonString(decoded, key);
    num? number(String key) {
      final value = decoded[key];
      if (value == null) return null;
      if (value is num && value.isFinite) return value;
      throw FormatException('Invalid $key');
    }

    DateTime? epochDate(String key) {
      final value = decoded[key];
      if (value == null) return null;
      if (value is int && value.abs() <= 8640000000000000) {
        return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
      }
      throw FormatException('Invalid $key');
    }

    return AppNotification(
      id: jsonId(row),
      createdAt: jsonDate(row, 'created_at'),
      visitId: field('visitId'),
      lotId: jsonRequiredString(decoded, 'lotId'),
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
      quantity: jsonNumber(decoded, 'quantity'),
      quantityUnit: jsonQuantityUnit(decoded, 'quantityUnit'),
      routeSequence: jsonInt(decoded, 'routeSequence'),
      // Stored payload timestamps are epoch milliseconds. The live completedAt
      // overlay is a PostgreSQL JSON timestamp string, as is row created_at.
      lotCreatedAt: epochDate('createdAt'),
      completedAt: jsonDate(decoded, 'completedAt'),
      version: jsonInt(decoded, 'version'),
      progressPercent: number('progressPercent')?.toDouble(),
      completedRouteSteps: jsonInt(decoded, 'completedRouteSteps'),
      totalRouteSteps: jsonInt(decoded, 'totalRouteSteps'),
      currentProcess: NotificationProcess.fromJson(decoded, 'current'),
      nextProcess: NotificationProcess.fromJson(decoded, 'next'),
      currentStep: NotificationStep.fromJson(decoded, 'current'),
      nextStep: NotificationStep.fromJson(decoded, 'next'),
      processExecutions: processExecutions,
      currentMachineId: field('currentMachineId'),
      currentMachineName: field('currentMachineName'),
      storageUnitCode: field('storageUnitCode'),
      cancellationReason: field('cancellationReason'),
    );
  }
}
