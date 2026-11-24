import '../../../core/data/page.dart';
import '../../../core/data/json_fields.dart';
import '../../../core/network/authenticated_api_client.dart';
import '../domain/app_notification.dart';
import '../../lots/data/lot_location_resolver.dart';

class NotificationsRepository {
  const NotificationsRepository(this._client);
  final AuthenticatedApiClient _client;

  Future<Page<AppNotification>> fetchPage(int page) async {
    final batch = Page.fromJson(
      await _client.get('notifications?page=$page&size=20'),
      AppNotification.fromJson,
    );
    final lotIds = batch.items
        .map((item) => item.lotId)
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    final statuses = <String, String>{};
    final trolleys = <String, String?>{};
    final locations = <String, String?>{};
    final locationTypes = <String, String?>{};
    final locationNames = <String, String?>{};
    final resolver = LotLocationResolver(_client.get);
    var next = 0;
    Future<void> fetchStatuses() async {
      while (next < lotIds.length) {
        final id = lotIds[next++];
        final lot = await _client.get('lots/${Uri.encodeComponent(id)}');
        final status = jsonString(lot, 'status');
        if (jsonId(lot) != id || status == null || status.trim().isEmpty) {
          throw const FormatException('Invalid notification lot response');
        }
        statuses[id] = status;
        trolleys[id] = jsonString(lot, 'trolley_id');
        locations[id] = jsonString(lot, 'current_location_id');
        locationTypes[id] = jsonString(lot, 'current_location_type');
        locationNames[id] = await resolver.resolve(lot);
      }
    }

    // Resolve each lot once per page, with bounded concurrency. Notification
    // events and payload status snapshots do not describe its current state.
    await Future.wait(
      List.generate(
        lotIds.length < 3 ? lotIds.length : 3,
        (_) => fetchStatuses(),
      ),
    );
    return Page(
      total: batch.total,
      items: List.unmodifiable(
        batch.items.map((item) {
          final status = statuses[item.lotId];
          return status == null
              ? item
              : item.withLotStatus(
                  status,
                  trolleyId: trolleys[item.lotId],
                  locationId: locations[item.lotId],
                  locationType: locationTypes[item.lotId],
                  locationName: locationNames[item.lotId],
                );
        }),
      ),
    );
  }
}
