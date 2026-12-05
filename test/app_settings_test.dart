import 'package:flutter_test/flutter_test.dart';
import 'package:nw_pad/app/app_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('debug configuration sets ten styles and lots per page', () async {
    final settings = await AppSettings.fromConfiguration();
    expect(settings.stylePageSize, 10);
    expect(settings.lotPageSize, 10);
    expect(settings.tagPageSize, 10);
    expect(settings.enableLotPause, isFalse);
  });

  test(
    'lot pause is disabled by default and can be enabled in configuration',
    () {
      expect(const AppSettings().enableLotPause, isFalse);
      expect(AppSettings.fromEnvironment().enableLotPause, isFalse);
      for (final value in [true, 'true']) {
        expect(
          AppSettings.fromEnvironment(
            defaults: {'ENABLE_LOT_PAUSE': value},
          ).enableLotPause,
          isTrue,
        );
      }
      for (final value in [false, 'false', null, '', 'invalid', 1]) {
        expect(
          AppSettings.fromEnvironment(
            defaults: {'ENABLE_LOT_PAUSE': value},
          ).enableLotPause,
          isFalse,
        );
      }
    },
  );

  test('page size accepts configuration values and defaults safely', () {
    expect(AppSettings.fromEnvironment().stylePageSize, 10);
    expect(AppSettings.fromEnvironment().lotPageSize, 10);
    expect(AppSettings.fromEnvironment().tagPageSize, 10);
    for (final value in [1, 15, '25', 100]) {
      expect(
        AppSettings.fromEnvironment(
          defaults: {'TAG_PAGE_SIZE': value},
        ).tagPageSize,
        int.parse(value.toString()),
      );
      expect(
        AppSettings.fromEnvironment(
          defaults: {'STYLE_PAGE_SIZE': value},
        ).stylePageSize,
        int.parse(value.toString()),
      );
      expect(
        AppSettings.fromEnvironment(
          defaults: {'LOT_PAGE_SIZE': value},
        ).lotPageSize,
        int.parse(value.toString()),
      );
    }
    for (final value in [null, '', 'invalid', 0, -1, 101, 2.5]) {
      expect(
        AppSettings.fromEnvironment(
          defaults: {'TAG_PAGE_SIZE': value},
        ).tagPageSize,
        10,
      );
      expect(
        AppSettings.fromEnvironment(
          defaults: {'STYLE_PAGE_SIZE': value},
        ).stylePageSize,
        10,
      );
      expect(
        AppSettings.fromEnvironment(
          defaults: {'LOT_PAGE_SIZE': value},
        ).lotPageSize,
        10,
      );
    }
  });
}
