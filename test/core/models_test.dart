import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/core/data/page.dart';
import 'package:nw_pad/features/lots/domain/lot.dart';
import 'package:nw_pad/features/nfc/domain/nfc_tag.dart';
import 'package:nw_pad/features/styles/domain/production_style.dart';

void main() {
  test(
    'given a stored lot, preserves its Storage Unit code without enabling ordinary trolley linking',
    () {
      final lot = Lot.fromJson({
        'id': 'lot',
        'lot_number': 'LOT-01',
        'status': 'IN_STORAGE',
        'current_location_type': 'STORAGE',
        'current_location_id': 'unit-1',
        'storage_unit_code': 'SU-001',
      });
      expect(lot.storageUnitCode, 'SU-001');
      expect(lot.currentLocation, 'STORAGE');
      expect(lot.canLink, isFalse);
      expect(
        () => Lot.fromJson({
          'id': 'lot',
          'lot_number': 'LOT-01',
          'status': 'IN_STORAGE',
          'storage_unit_code': 1,
        }),
        throwsFormatException,
      );
    },
  );

  test(
    'style quantity uses the backend total without deriving it from lots',
    () {
      final style = ProductionStyle.fromJson({
        'id': 'style',
        'style_number': 'STYLE-01',
        'status': 'RELEASED',
        'lot_count': 20,
        'lot_quantity': 100,
        'total_quantity': 1775,
      });
      expect(style.totalQuantity, 1775);
      expect(
        ProductionStyle.fromJson({
          'id': 'style',
          'style_number': 'STYLE-01',
          'status': 'RELEASED',
          'total_quantity': 0,
        }).totalQuantity,
        0,
      );
      expect(
        () => ProductionStyle.fromJson({
          'id': 'style',
          'lot_count': 20,
          'lot_quantity': 100,
        }),
        throwsFormatException,
      );
    },
  );

  test('malformed API data produces a catchable parsing error', () {
    expect(() => Lot.fromJson({'id': null}), throwsFormatException);
    expect(
      () => ProductionStyle.fromJson({'id': 'style', 'lot_count': 'ten'}),
      throwsFormatException,
    );
    expect(
      () => Page<Lot>.fromJson({
        'items': [null],
        'page': 0,
        'size': 20,
        'totalElements': 1,
      }, Lot.fromJson),
      throwsFormatException,
    );
    expect(
      () => Page<Lot>.fromJson({
        'items': [],
        'page': 0,
        'size': 20,
        'totalElements': -1,
      }, Lot.fromJson),
      throwsFormatException,
    );
  });

  test('tag matching preserves exact UID comparison across separators', () {
    const tag = NfcTag(
      uid: '04:AA:BB:CC',
      assetType: 'TROLLEY',
      trolleyId: 'trolley',
    );
    expect(tag.isTrolley, isTrue);
    expect(tag.matches('04-aa-bb-cc'), isTrue);
    expect(tag.matches('04AABB'), isFalse);
    expect(tag.matches('CCBBAA04'), isFalse);
  });
}
