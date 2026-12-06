import '../../support/test_app.dart';
import 'dart:async';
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
    'picker pages automatically, retries failures, and stops at the end',
    (tester) async {
      // Keep the first page of compact rows outside the prefetch threshold
      // until the test explicitly scrolls to the bottom.
      tester.view.physicalSize = const Size(390, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final requests = <int>[];
      final nextPage = Completer<Map<String, Object?>>();
      var nextPageAttempts = 0;
      Map<String, Object?> page(int number) => {
        'items': List.generate(
          10,
          (index) => {
            'id': 'style-${number * 10 + index}',
            'style_number': 'STYLE-${number * 10 + index}',
            'total_quantity': 0,
            'description': 'Style description',
            'status': 'RELEASED',
          },
        ),
        'page': 0,
        'size': 20,
        'totalElements': 30,
      };
      final controller = StylesController(
        repository: StylesRepository((path) async {
          final number = int.parse(Uri.parse(path).queryParameters['page']!);
          requests.add(number);
          if (number == 1 && nextPageAttempts++ == 0) return nextPage.future;
          return page(number);
        }),
        pageSize: 10,
      );
      addTearDown(controller.dispose);
      await controller.refresh();
      await tester.pumpWidget(
        TestApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    showDragHandle: true,
                    builder: (_) => StylePickerSheet(
                      controller: controller,
                      selectedStyleId: 'style-0',
                    ),
                  );
                },
                child: const Text('Open picker'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open picker'));
      await tester.pumpAndSettle();
      expect(requests, [0]);
      expect(find.text('Style description'), findsNothing);
      final searchBounds = tester.getRect(find.byType(TextField));
      final scroll = tester
          .widget<CustomScrollView>(find.byType(CustomScrollView))
          .controller!;
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(requests, [0, 1]);
      expect(controller.styles.length, 10);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump(const Duration(milliseconds: 100));
      expect(requests, [0, 1]);
      nextPage.completeError(Exception('Network unavailable'));
      await tester.pumpAndSettle();
      expect(controller.styles.length, 10);
      expect(requests, [0, 1]);
      await tester.ensureVisible(find.text('Retry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(controller.styles.length, 20);
      expect(tester.getRect(find.byType(TextField)), searchBounds);
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(controller.styles.length, 30);
      expect(controller.hasMore, isFalse);
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(requests, [0, 1, 1, 2]);
      expect(find.text('Load more'), findsNothing);
      await tester.tap(find.byTooltip('Close style filter'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
    },
  );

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
              (index) => {
                'id': 'style-$index',
                'style_number': 'STYLE-$index',
                'total_quantity': 0,
                'status': 'RELEASED',
              },
            ),
            'page': 0,
            'size': 20,
            'totalElements': 10,
          },
        ),
        pageSize: 10,
      );
      await controller.refresh();
      final boundaryKey = GlobalKey();
      await tester.pumpWidget(
        TestApp(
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
