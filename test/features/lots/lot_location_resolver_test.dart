import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/features/lots/data/lot_location_resolver.dart';
import 'package:nw_pad/core/network/api_failure.dart';

void main() {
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
    'STORAGE': 'storage-locations',
    'STORAGE_AREA': 'storage-areas',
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
        expect(await resolver.resolve(row), 'Wet Processing');
        expect(await resolver.resolve(row), 'Wet Processing');
        expect(requests, ['${resource.value}/location-id']);
      },
    );
  }
  test('unavailable optional asset metadata does not hide lot cards', () async {
    final resolver = LotLocationResolver(
      (_) async => throw const ApiFailure(ApiFailureKind.access, status: 403),
    );
    expect(
      await resolver.resolve({
        'current_location_type': 'PROCESS_AREA',
        'current_location_id': 'station-id',
      }),
      isNull,
    );
  });
  test('preserves a current process name supplied by the backend', () async {
    final resolver = LotLocationResolver(
      (_) async => throw StateError('Unnecessary lookup'),
    );
    expect(
      await resolver.resolve({
        'current_location_type': 'PROCESS_AREA',
        'current_process': 'Garment Washing',
        'current_location_id': 'station-id',
      }),
      'Garment Washing',
    );
  });
}
