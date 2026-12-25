import '../../../core/data/page.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../domain/app_notification.dart';
import '../domain/manager_process_scope.dart';
import '../../lots/data/lot_location_resolver.dart';

class NotificationsRepository {
  const NotificationsRepository(this._client);
  final AuthenticatedApiClient _client;

  Future<ManagerProcessScope> managerScope() async =>
      ManagerProcessScope.fromJson(await _client.get('auth/me'));

  Future<Page<AppNotification>> fetchPage(
    int page, {
    ManagerProcessScope? scope,
    String search = '',
    List<String> statuses = const [],
    String? processStatus,
  }) async {
    final currentScope = scope ?? await managerScope();
    if (currentScope.processesByStation.isEmpty) {
      return const Page(items: [], total: 0);
    }
    final batch = Page.fromJson(
      await _client.get(
        Uri(
          path: 'notifications',
          queryParameters: {
            'page': '$page',
            'size': '20',
            if (search.trim().isNotEmpty) 'search': search.trim(),
            if (statuses.isNotEmpty) 'status': statuses.join(','),
            'processStatus': ?processStatus,
          },
        ).toString(),
      ),
      AppNotification.fromJson,
    );
    final results = List<AppNotification?>.filled(batch.items.length, null);
    final resolver = LotLocationResolver(_client.get);
    var next = 0;
    Future<void> hydrate() async {
      while (next < batch.items.length) {
        final index = next++;
        final item = batch.items[index];
        final processIds = currentScope.processesByStation[item.stationId];
        // /notifications supplies the live route/destination, including on older records.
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
        final status = item.lotStatus;
        if (!const {
          'DISPATCHED',
          'AT_STATION',
          'IN_PROCESS',
          'IN_STORAGE',
          'AT_QC',
          'READY_FOR_DISPATCH',
          'CANCELLED',
        }.contains(status)) {
          continue;
        }
        final own = item.processExecutions
            .where(
              (process) =>
                  processIds.contains(process.processId) &&
                  (status == 'CANCELLED' || !process.superseded),
            )
            .toList(growable: false);
        if (own.isEmpty) continue;
        final unfinished = own.any((process) => !process.finished);
        // Keep the completed station's card until trolley linking and dispatch finish.
        if (status != 'CANCELLED' &&
            (status == 'READY_FOR_DISPATCH' ? unfinished : !unfinished)) {
          continue;
        }
        final location = <String, Object?>{
          'current_location_type': item.locationType,
          'current_location_id': item.locationId,
          'trolley_code': item.trolleyCode,
          'storage_unit_code': item.storageUnitCode,
        };
        results[index] = item.withWorkContext(
          locationName: item.locationType == 'PROCESS_AREA'
              ? item.currentMachineName ?? item.currentProcess.name
              : await resolver.resolve(location),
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
