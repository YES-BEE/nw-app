import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/core/network/api_failure.dart';
import 'package:nw_pad/features/lots/data/storage_units_repository.dart';
import 'package:nw_pad/features/lots/presentation/storage_units_controller.dart';

class _Session implements RequestAuthorizer {
  @override
  Future<T> authorize<T>(Future<T> Function(String token) operation) =>
      operation('token');
}

class _Api implements ResourceApi {
  final requests = <String>[];
  ApiFailure? failure;
  Completer<Map<String, Object?>>? gate;
  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    requests.add(path);
    if (failure case final error?) throw error;
    if (gate case final pending?) return pending.future;
    final page = int.parse(Uri.parse(path).queryParameters['page']!);
    return {
      'items': [
        {
          'id': 'unit-$page',
          'station_id': 'station',
          'storage_area_id': 'area',
          'code': 'U$page',
          'name': 'Unit $page',
          'active': page > 0,
          'version': 0,
        },
      ],
      'page': page,
      'size': 1,
      'totalElements': 2,
    };
  }
}

void main() {
  StorageUnitsController controller(_Api api) => StorageUnitsController(
    repository: StorageUnitsRepository(
      AuthenticatedApiClient(transport: api, session: _Session()),
    ),
    areaId: 'area',
    pageSize: 1,
  );

  test('inactive page advances source pagination to active units', () async {
    final api = _Api();
    final state = controller(api);
    await state.load();
    expect(state.units, isEmpty);
    expect(state.hasMore, isTrue);
    await state.load();
    expect(state.units.single.id, 'unit-1');
    expect(state.hasMore, isFalse);
    expect(api.requests, [
      'storage-areas/area/units?page=0&size=1',
      'storage-areas/area/units?page=1&size=1',
    ]);
    state.dispose();
  });

  test('backend error is preserved and retry requests the same page', () async {
    final api = _Api()
      ..failure = const ApiFailure(
        ApiFailureKind.request,
        status: 409,
        message: 'Area access denied',
      );
    final state = controller(api);
    await state.load();
    expect(state.errorMessage, 'Area access denied');
    expect(state.failed, isTrue);
    api.failure = null;
    await state.load();
    expect(state.failed, isFalse);
    expect(api.requests[0], api.requests[1]);
    state.dispose();
  });

  test('late response after disposal does not notify listeners', () async {
    final api = _Api()..gate = Completer<Map<String, Object?>>();
    final state = controller(api);
    final load = state.load();
    state.dispose();
    api.gate!.complete({'items': [], 'page': 0, 'size': 1, 'totalElements': 0});
    await load;
    expect(state.units, isEmpty);
  });
}
