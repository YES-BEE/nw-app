import '../../../core/data/page.dart';
import '../../../core/data/json_fields.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../domain/app_notification.dart';
import '../domain/manager_process_scope.dart';
import '../../lots/data/lot_location_resolver.dart';
import '../../lots/data/lot_work_repository.dart';
import '../../lots/domain/process_execution.dart';

class NotificationsRepository {
  const NotificationsRepository(this._client);
  final AuthenticatedApiClient _client;

  Future<ManagerProcessScope> managerScope() async =>
      ManagerProcessScope.fromJson(await _client.get('auth/me'));

  Future<Page<AppNotification>> fetchPage(
    int page, {
    ManagerProcessScope? scope,
  }) async {
    final currentScope = scope ?? await managerScope();
    if (currentScope.processesByStation.isEmpty) {
      return const Page(items: [], total: 0);
    }
    final batch = Page.fromJson(
      await _client.get('notifications?page=$page&size=20'),
      AppNotification.fromJson,
    );
    final results = List<AppNotification?>.filled(batch.items.length, null);
    final lots = <String, Future<Map<String, Object?>>>{};
    final visits = <String, Future<List<ProcessExecution>>>{};
    final resolver = LotLocationResolver(_client.get);
    final work = LotWorkRepository(_client);
    var next = 0;
    Future<void> hydrate() async {
      while (next < batch.items.length) {
        final index = next++;
        final item = batch.items[index];
        final processIds = currentScope.processesByStation[item.stationId];
        // Missing scope/route identity is not evidence that a historical visit is current.
        if (!item.hasLotContext ||
            processIds == null ||
            processIds.isEmpty ||
            item.routeSequence == null ||
            item.routeSequence! < 1 ||
            (item.currentStep.stationId != null &&
                item.currentStep.stationId != item.stationId) ||
            (item.currentStep.sequence != null &&
                item.currentStep.sequence != item.routeSequence)) {
          continue;
        }
        Map<String, Object?> lot;
        try {
          lot = await lots.putIfAbsent(
            item.lotId!,
            () => _client.get('lots/${Uri.encodeComponent(item.lotId!)}'),
          );
        } on ApiFailure catch (error) {
          if (error.status == 403 || error.status == 404) continue;
          rethrow;
        }
        final status = jsonString(lot, 'status');
        if (jsonId(lot) != item.lotId || status == null) {
          throw const FormatException('Invalid notification lot response');
        }
        if (!const {
              'DISPATCHED',
              'AT_STATION',
              'IN_PROCESS',
              'IN_STORAGE',
              'AT_QC',
              'READY_FOR_DISPATCH',
            }.contains(status) ||
            jsonInt(lot, 'current_route_sequence') != item.routeSequence) {
          continue;
        }
        List<ProcessExecution> executions;
        try {
          executions = await visits.putIfAbsent(
            item.visitId!,
            () => work.processes(item.visitId!),
          );
        } on ApiFailure catch (error) {
          if (error.status == 403 || error.status == 404) continue;
          rethrow;
        }
        final own = executions
            .where(
              (process) =>
                  processIds.contains(process.processId) && !process.superseded,
            )
            .toList(growable: false);
        if (own.isEmpty) continue;
        final unfinished = own.any((process) => !process.finished);
        // Keep the completed station's card until trolley linking and dispatch finish.
        if (status == 'READY_FOR_DISPATCH' ? unfinished : !unfinished) continue;
        final location = Map<String, Object?>.of(lot);
        if (status != 'DISPATCHED' &&
            location['current_location_type'] == 'PROCESS_AREA') {
          final active = own.where((process) => !process.finished).toList();
          if (active.isNotEmpty) {
            location['current_location_name'] = active.first.name;
          }
        }
        final quantity = lot.containsKey('quantity')
            ? lot['quantity']
            : item.quantity;
        if (quantity != null && (quantity is! num || !quantity.isFinite)) {
          throw const FormatException('Invalid lot quantity');
        }
        results[index] = item.withLotStatus(
          status,
          trolleyId: jsonString(lot, 'trolley_id'),
          trolleyCode: jsonString(lot, 'trolley_code'),
          locationId: jsonString(lot, 'current_location_id'),
          locationType: jsonString(lot, 'current_location_type'),
          locationName: await resolver.resolve(location),
          quantity: quantity as num?,
          snapshotIsCurrent:
              item.version != null && jsonInt(lot, 'version') == item.version,
          processes: List.unmodifiable(own),
        );
      }
    }

    await Future.wait(
      List.generate(
        batch.items.length < 3 ? batch.items.length : 3,
        (_) => hydrate(),
      ),
    );
    return Page(
      total: batch.total,
      sourceCount: batch.items.length,
      items: List.unmodifiable(results.whereType<AppNotification>()),
    );
  }
}
