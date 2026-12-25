import 'dart:async';
import 'dart:convert';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';
import 'auth_fakes.dart';

const activeStatusQuery =
    '&status=DISPATCHED%2CAT_STATION%2CIN_PROCESS%2CIN_STORAGE%2CAT_QC%2CREADY_FOR_DISPATCH%2CCANCELLED';

class ReceivingApiFake extends FakeAuthApi implements ResourceApi {
  ReceivingApiFake({int count = 2})
    : records = List.generate(
        count,
        (index) => {
          'id': 'notice-$index',
          'event_type': 'INCOMING_LOT',
          'created_at': '2026-11-23T10:00:00Z',
          'payload': <String, Object?>{
            'visitId': 'visit-$index',
            'lotId': 'lot-$index',
            'lotNumber': 'LOT-$index',
            'styleNumber': 'STYLE-01',
            'destinationStation': 'STATION-01',
            'destinationStationId': 'station-1',
            'routeSequence': 1,
            'quantityUnit': 'KG',
            'quantity': 100,
            'version': 7,
          },
        },
      );
  final List<Map<String, Object?>> records;
  final requests = <String>[];
  Completer<Map<String, Object?>>? notificationGate;
  Map<String, Object?>? placement;
  String? failurePath;
  ApiFailure? scanFailure;
  Map<String, Object?>? tagOverride;
  final lotStatuses = <String, String>{};
  final lotStationIds = <String, String>{};
  final lotVisitIds = <String, String>{};
  final lotProgress = <String, num>{};
  final lotQuantities = <String, num?>{};
  final omittedPayloadFields = <String, Set<String>>{};
  bool preserveProcessStatuses = false;
  final lotRouteSequences = <String, int>{};
  final lotVersions = <String, int>{};
  final lotProcessRows = <String, List<Map<String, Object?>>>{};
  final assignments = <Map<String, Object?>>[
    {
      'processId': 'process-1',
      'stationId': 'station-1',
      'activeOnShift': true,
      'processActive': true,
      'stationActive': true,
    },
  ];
  final lotTrolleys = <String, String>{};
  Completer<Map<String, Object?>>? dispatchGate;
  Map<String, Object?>? dispatchBody;
  final lotLocations = <String, String>{};
  final processRows = <Map<String, Object?>>[
    {
      'id': 'execution-1',
      'process_id': 'process-1',
      'name': 'Washing',
      'status': 'PENDING',
      'nfc_mode': 'PROCESS',
      'quality': false,
    },
  ];
  Map<String, Object?>? processBody;
  Map<String, Object?>? retrievalBody;
  bool finalQuality = false;

  List<Map<String, Object?>> executionsFor(String lotId) => [
    for (final (index, row) in (lotProcessRows[lotId] ?? processRows).indexed)
      <String, Object?>{
        'name': 'Washing',
        'code': 'P-01',
        'quality': false,
        'nfc_mode': 'PROCESS',
        'sequence_no': index + 1,
        'started_at': null,
        'completed_at': null,
        'reason': null,
        'version': 1,
        ...row,
        if (!preserveProcessStatuses &&
            lotStatuses[lotId] == 'READY_FOR_DISPATCH')
          'status': 'COMPLETED',
      },
  ];

  Map<String, Object?> liveRecord(Map<String, Object?> record) {
    final stored = Map<String, Object?>.from(record['payload'] as Map);
    final id = stored['lotId'] as String;
    final sequence = lotRouteSequences[id] ?? 1;
    final station = lotStationIds[id] ?? 'station-$sequence';
    final payload = <String, Object?>{
      ...stored,
      'lotStatus': lotStatuses[id] ?? 'DISPATCHED',
      'routeSequence': sequence,
      'destinationStationId': station,
      'destinationStation': station == 'station-1'
          ? 'STATION-01'
          : 'STATION-02',
      'visitId':
          lotVisitIds[id] ??
          (sequence == 1
              ? 'visit-${id.substring(4)}'
              : 'visit-${id.substring(4)}-step-$sequence'),
      'currentStepStationId': station,
      'currentStepSequence': sequence,
      'quantityUnit': 'KG',
      'quantity': lotQuantities.containsKey(id) ? lotQuantities[id] : 100,
      'version': lotVersions[id] ?? 7,
      'progressPercent': lotProgress[id] ?? stored['progressPercent'],
      'trolleyId': lotTrolleys[id],
      'trolleyCode': lotTrolleys.containsKey(id) ? 'Trolley 01' : null,
      'currentLocationType': lotTrolleys.containsKey(id)
          ? 'TROLLEY'
          : lotLocations.containsKey(id)
          ? 'STORAGE'
          : 'PROCESS_AREA',
      'currentLocationId': lotLocations[id],
      'storageUnitCode': lotStatuses[id] == 'IN_STORAGE' ? 'SU-001' : null,
      'processExecutions': executionsFor(id),
    };
    for (final key in omittedPayloadFields[id] ?? <String>{}) {
      payload.remove(key);
    }
    return {...record, 'payload': payload};
  }

  List<Map<String, Object?>> get liveRecords =>
      records.map(liveRecord).toList();

  @override
  Future<AuthProfile> profile(String token) async => const AuthProfile(
    username: 'manager',
    displayName: 'Manager',
    mustChangePassword: false,
    role: 'PROCESS_MANAGER',
  );

  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    requests.add('$method $path');
    if (path == 'auth/me') return {'processAssignments': assignments};
    if (path == failurePath && scanFailure != null) throw scanFailure!;
    if (path.startsWith('process-executions/')) {
      processBody = body;
      final action = path.split('/').last;
      final status = switch (action) {
        'start' || 'resume' => 'IN_PROGRESS',
        'pause' => 'PAUSED',
        'unblock' => 'PENDING',
        _ => 'COMPLETED',
      };
      processRows.first['status'] = status;
      if (status == 'COMPLETED') {
        (records.first['payload'] as Map<String, Object?>).remove(
          'currentMachineName',
        );
      }
      if (action == 'start') {
        lotTrolleys.remove('lot-0');
        lotLocations.remove('lot-0');
        if (tagOverride?['asset_type'] == 'MACHINE') {
          (records.first['payload']
                  as Map<String, Object?>)['currentMachineName'] =
              tagOverride!['machine_name'];
        }
      }
      lotStatuses['lot-0'] = status == 'COMPLETED'
          ? (finalQuality ? 'COMPLETED' : 'READY_FOR_DISPATCH')
          : 'IN_PROCESS';
      return {'id': 'execution-1', 'status': status};
    }
    if (path.startsWith('storage-units/')) {
      retrievalBody = body;
      lotStatuses['lot-0'] = 'AT_STATION';
      lotTrolleys['lot-0'] = body!['trolleyId'] as String;
      return {
        'retrieved': true,
        'lotId': body['lotId'],
        'trolleyId': body['trolleyId'],
      };
    }
    if (path.endsWith('/dispatch')) {
      dispatchBody = body;
      final id = path.split('/')[1];
      final result = dispatchGate == null
          ? {
              'lotId': id,
              'visitId': 'next-visit',
              'destinationStationId': 'station-2',
              'destinationStation': 'STATION-02',
            }
          : await dispatchGate!.future;
      lotStatuses[id] = 'DISPATCHED';
      lotRouteSequences[id] = (lotRouteSequences[id] ?? 1) + 1;
      return result;
    }
    if (path.endsWith('/trolley-link')) {
      final id = path.split('/')[1];
      lotTrolleys[id] = body!['trolleyId']! as String;
      return {'trolley_id': body['trolleyId']};
    }
    if (path.startsWith('lots/')) {
      final id = Uri.decodeComponent(path.substring(5));
      return {
        'id': id,
        'lot_number': 'LOT-${id.substring(4)}',
        'status': lotStatuses[id] ?? 'DISPATCHED',
        'current_route_sequence': lotRouteSequences[id] ?? 1,
        'quantityUnit': 'KG',
        'quantity': 100,
        'version': lotVersions[id] ?? 7,
        'trolley_id': lotTrolleys[id],
        'trolley_code': lotTrolleys.containsKey(id) ? 'Trolley 01' : null,
        'current_location_type': lotTrolleys.containsKey(id)
            ? 'TROLLEY'
            : lotLocations.containsKey(id)
            ? 'STORAGE'
            : 'PROCESS_AREA',
        'current_location_id': lotLocations[id],
      };
    }
    if (path.startsWith('notifications?')) {
      if (notificationGate case final gate?) return gate.future;
      final page = int.parse(Uri.parse(path).queryParameters['page']!);
      final search = (Uri.parse(path).queryParameters['search'] ?? '')
          .toLowerCase();
      final statuses = Uri.parse(path).queryParameters['status']?.split(',');
      final processStatus = Uri.parse(path).queryParameters['processStatus'];
      final matching = liveRecords
          .where(
            (row) =>
                jsonEncode(row).toLowerCase().contains(search) &&
                (statuses == null ||
                    statuses.contains((row['payload'] as Map)['lotStatus'])) &&
                (processStatus == null ||
                    ((row['payload'] as Map)['processExecutions'] as List)
                        .cast<Map<String, Object?>>()
                        .any(
                          (execution) =>
                              execution['status'] == processStatus &&
                              assignments.any(
                                (assignment) =>
                                    assignment['processId'] ==
                                        execution['process_id'] &&
                                    assignment['stationId'] ==
                                        (row['payload']
                                            as Map)['destinationStationId'],
                              ),
                        )),
          )
          .toList();
      return {
        'items': matching.skip(page * 20).take(20).toList(),
        'page': page,
        'size': 20,
        'totalElements': matching.length,
      };
    }
    if (path == 'nfc/resolve') {
      if (tagOverride case final tag?) return {'uid': body!['uid'], ...tag};
      return body?['uid'] == 'trolley'
          ? {
              'uid': body!['uid'],
              'asset_type': 'TROLLEY',
              'trolley_id': 'trolley-1',
              'lot_id': 'lot-0',
              'lot_status': 'DISPATCHED',
            }
          : {
              'uid': body!['uid'],
              'asset_type': 'MACHINE',
              'process_id': 'process-1',
              'station_code': 'STATION-01',
            };
    }
    if (path.startsWith('station-visits/') && path.contains('/processes?')) {
      final visit = path.split('/')[1];
      final matches = lotVisitIds.entries.where(
        (entry) => entry.value == visit,
      );
      final lotId = matches.isNotEmpty
          ? matches.first.key
          : visit.replaceFirst('visit-', 'lot-').split('-step-').first;
      final view = executionsFor(lotId);
      return {
        'items': view,
        'page': 0,
        'size': 20,
        'totalElements': view.length,
      };
    }
    if (path == 'station-visits/visit-0/receive-and-place') {
      placement = body;
      lotTrolleys.remove('lot-0');
      if (body?['destinationType'] == 'STORAGE') {
        lotLocations['lot-0'] = body!['storageLocationId']! as String;
      } else {
        lotLocations.remove('lot-0');
      }
      lotStatuses['lot-0'] = body?['destinationType'] == 'PROCESS_AREA'
          ? 'AT_STATION'
          : 'IN_STORAGE';
      return {
        'lotId': 'lot-0',
        'destinationType': body?['destinationType'],
        'placedAt': '2026-11-26T13:33:08Z',
      };
    }
    throw StateError('Unexpected request: $method $path');
  }
}
