import 'dart:ui' as ui;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/app/app_theme.dart';
import 'package:nw_pad/features/styles/data/styles_repository.dart';
import 'package:nw_pad/features/styles/presentation/styles_controller.dart';
import 'package:nw_pad/features/styles/presentation/style_picker_sheet.dart';

void main() {
  testWidgets(
    'picker search stays fixed and selected-row ink is clipped below it',
    (tester) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = StylesController(
        repository: StylesRepository(
          (_) async => {
            'items': List.generate(
              10,
              (index) => {'id': 'style-$index', 'style_number': 'STYLE-$index'},
            ),
            'totalElements': 10,
          },
        ),
        pageSize: 10,
      );
      await controller.refresh();
      final boundaryKey = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.standard,
          home: Scaffold(
            backgroundColor: AppColors.background,
            body: RepaintBoundary(
              key: boundaryKey,
              child: Material(
                color: AppColors.background,
                child: StylePickerSheet(
                  controller: controller,
                  selectedStyleId: 'style-0',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final search = find.byType(TextField);
      final searchBounds = tester.getRect(search);
      final scroll = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      expect(scroll.controller!.position.maxScrollExtent, greaterThan(28));
      scroll.controller!.jumpTo(28);
      await tester.pumpAndSettle();
      expect(tester.getRect(search), searchBounds);
      final viewport = tester.getRect(find.byType(CustomScrollView));
      expect(viewport.top, greaterThan(searchBounds.bottom));
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(boundaryKey),
      );
      final sample = boundary.globalToLocal(
        Offset(searchBounds.left + 8, searchBounds.bottom + 8),
      );
      final rgba = await tester.runAsync(() async {
        final picture = await boundary.toImage(pixelRatio: 1);
        try {
          final data = (await picture.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          final offset =
              (sample.dy.floor() * picture.width + sample.dx.floor()) * 4;
          return List.generate(4, (channel) => data.getUint8(offset + channel));
        } finally {
          picture.dispose();
        }
      });
      // The gap below search must retain the navy background, not selected-row ink.
      expect(rgba, [0, 16, 45, 255]);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );
}
