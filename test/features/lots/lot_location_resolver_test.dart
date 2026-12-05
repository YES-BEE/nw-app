import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/features/lots/data/lot_location_resolver.dart';
import 'package:nw_pad/features/lots/data/lots_repository.dart';
import 'package:nw_pad/core/network/api_failure.dart';

void main() {
  test(
    'storage location uses the supplied unit code without asset lookups',
    () async {
      final resolver = LotLocationResolver(
        (_) async => throw StateError('Unexpected lookup'),
      );
      expect(
        await resolver.resolve({
          'current_location_type': 'STORAGE',
          'current_location_id': 'unit',
          'storage_unit_code': 'SU-001',
        }),
        'SU-001',
      );
      await expectLater(
        resolver.resolve({
          'current_location_type': 'STORAGE',
          'current_location_id': 'unit',
        }),
        throwsFormatException,
      );
    },
  );

  test(
    'linked lot location uses trolley identity instead of an older process location',
    () async {
      final requests = <String>[];
      final repository = LotsRepository((path) async {
        requests.add(path);
        return {
          'items': [
            {
              'id': 'lot',
              'lot_number': 'LOT-01',
              'status': 'DISPATCHED',
              'trolley_id': 'trolley',
              'trolley_code': 'Trolley 01',
              'current_location_type': 'PROCESS_AREA',
              'current_location_id': 'station',
            },
          ],
          'page': 0,
          'size': 10,
          'totalElements': 1,
        };
      });
      final page = await repository.fetchPage(
        styleId: 'style',
        page: 0,
        size: 10,
      );
      expect(page.items.single.currentLocationName, 'Trolley 01');
      expect(requests, ['styles/style/lots?page=0&size=10']);
    },
  );

  test('uses actual trolley code without another request', () async {
    final resolver = LotLocationResolver(
      (_) async => throw StateError('Unnecessary asset lookup'),
    );
    expect(
      await resolver.resolve({
        'current_location_type': 'TROLLEY',
        'current_location_id': 'trolley-id',
        'trolley_code': 'Trolley 01',
      }),
      'Trolley 01',
    );
  });
  for (final resource in {
    'PROCESS_AREA': 'stations',
    'TROLLEY': 'trolleys',
  }.entries) {
    test(
      'resolves ${resource.key} asset name once for shared location IDs',
      () async {
        final requests = <String>[];
        final resolver = LotLocationResolver((path) async {
          requests.add(path);
          return {'name': 'Wet Processing', 'code': 'WP-01'};
        });
        final row = {
          'current_location_type': resource.key,
          'current_location_id': 'location-id',
        };
        expect(
          await resolver.resolve(row),
          resource.key == 'TROLLEY' ? 'WP-01' : 'Wet Processing',
        );
        expect(
          await resolver.resolve(row),
          resource.key == 'TROLLEY' ? 'WP-01' : 'Wet Processing',
        );
        expect(requests, ['${resource.value}/location-id']);
      },
    );
  }
  test('asset lookup errors are propagated without fallback labels', () async {
    final resolver = LotLocationResolver(
      (_) async => throw const ApiFailure(ApiFailureKind.access, status: 403),
    );
    expect(
      resolver.resolve({
        'current_location_type': 'PROCESS_AREA',
        'current_location_id': 'station-id',
      }),
      throwsA(isA<ApiFailure>()),
    );
  });
  test(
    'ignores noncontract location aliases and reads the station name',
    () async {
      final resolver = LotLocationResolver(
        (_) async => {'name': 'Actual station'},
      );
      expect(
        await resolver.resolve({
          'current_location_type': 'PROCESS_AREA',
          'current_process': 'Garment Washing',
          'current_location_id': 'station-id',
        }),
        'Actual station',
      );
    },
  );
}
