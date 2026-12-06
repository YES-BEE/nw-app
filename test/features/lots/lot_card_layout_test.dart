import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/app/app_theme.dart';
import 'package:nw_pad/app/widgets/production_card_layout.dart';
import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/features/lots/data/lot_work_repository.dart';
import 'package:nw_pad/features/lots/domain/process_execution.dart';
import 'package:nw_pad/features/lots/domain/lot.dart';
import 'package:nw_pad/features/lots/presentation/widgets/incoming_lot_card.dart';
import 'package:nw_pad/features/lots/presentation/widgets/lot_card_frame.dart';
import 'package:nw_pad/features/lots/presentation/widgets/lot_processing_time.dart';
import 'package:nw_pad/features/lots/presentation/widgets/lot_list_item.dart';
import 'package:nw_pad/features/lots/presentation/widgets/process_manager_work_card.dart';
import 'package:nw_pad/features/notifications/domain/app_notification.dart';
import 'package:nw_pad/features/notifications/domain/notification_route.dart';
import 'package:nw_pad/features/styles/presentation/widgets/style_overview_card.dart';
import '../../support/receiving_api_fake.dart';
import '../../support/nfc_fakes.dart';
import '../../support/test_app.dart';

class _Session implements RequestAuthorizer {
  @override
  Future<T> authorize<T>(Future<T> Function(String token) operation) =>
      operation('token');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final text = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'));
    await text.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  for (final width in [320.0, 390.0]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets(
        'compact style cards and lot spacing at width $width and text scale $scale',
        (tester) async {
          tester.view.physicalSize = Size(width, 1800);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final api = ReceivingApiFake();
          final repository = LotWorkRepository(
            AuthenticatedApiClient(transport: api, session: _Session()),
          );
          AppNotification item(
            String id,
            String status, {
            bool quality = false,
          }) => AppNotification(
            id: id,
            visitId: id,
            lotId: id,
            lotNumber: 'LOT-Style001-$id',
            styleNumber: 'Style 001',
            lotStatus: 'IN_PROCESS',
            quantity: 12,
            locationType: 'PROCESS_AREA',
            locationName: 'Washer 02',
            currentProcess: NotificationProcess(
              name: 'Quality Check',
              executionId: id,
            ),
            nextProcess: id == '006'
                ? const NotificationProcess()
                : const NotificationProcess(name: 'Dispatch'),
            processes: [
              ProcessExecution(
                id: id,
                processId: 'process',
                name: 'Quality Check',
                status: status,
                nfcMode: 'DEVICES',
                quality: quality,
                startedAt: status == 'PENDING'
                    ? null
                    : DateTime.now().subtract(const Duration(hours: 1)),
              ),
              if (id == '005')
                const ProcessExecution(
                  id: 'second',
                  processId: 'second-process',
                  name: 'Packing',
                  status: 'PENDING',
                  nfcMode: 'PROCESS',
                  quality: false,
                ),
            ],
          );
          await tester.pumpWidget(
            TestApp(
              theme: AppTheme.standard,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                backgroundColor: AppColors.background,
                body: SingleChildScrollView(
                  child: Container(
                    color: AppColors.background,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        StyleOverviewCard(
                          title: 'Style 001',
                          releasedAt: DateTime(2026, 11, 25),
                          hasReleaseDate: true,
                          lotCount: '20',
                          totalQuantity: '240 kg',
                          status: 'In Production',
                          statusColor: AppColors.dispatchBackground,
                          onTap: () {},
                        ),
                        LotListItem(
                          key: const ValueKey('sc-spacing'),
                          lot: const Lot(
                            id: 'sc',
                            number: 'LOT-SC-001',
                            quantity: 12,
                            status: 'READY',
                            currentLocation: 'PROCESS_AREA',
                            currentLocationName: 'Washer 02',
                          ),
                          styleNumber: 'Style 001',
                          onLink: () {},
                        ),
                        IncomingLotCard(
                          lot: (
                            visitId: 'incoming',
                            lotId: 'incoming',
                            number: 'LOT-Style001-002',
                            station: '01',
                            styleNumber: 'Style 001',
                          ),
                          details: item('002', 'PENDING'),
                          locationType: 'TROLLEY',
                          locationName: 'Trolley 01',
                          onReceive: () {},
                        ),
                        const LotListItem(
                          key: ValueKey('sc-linked-compact'),
                          lot: Lot(
                            id: 'sc-linked',
                            number: 'LOT-SC-002',
                            quantity: 12,
                            status: 'DISPATCHED',
                            trolleyId: 'trolley',
                            trolleyCode: 'Trolley 01',
                          ),
                          styleNumber: 'Style 001',
                        ),
                        LotListItem(
                          key: const ValueKey('sc-reassign'),
                          lot: const Lot(
                            id: 'sc-reassign',
                            number: 'LOT-SC-003',
                            quantity: 12,
                            status: 'DISPATCHED',
                            currentRouteSequence: 1,
                            trolleyId: 'trolley',
                            trolleyCode: 'Trolley 01',
                          ),
                          styleNumber: 'Style 001',
                          onReassign: () {},
                        ),
                        for (final state in [
                          (id: '003', status: 'PENDING'),
                          (id: '001', status: 'IN_PROGRESS'),
                          (id: '004', status: 'PAUSED'),
                          (id: '005', status: 'IN_PROGRESS'),
                          (id: '006', status: 'IN_PROGRESS'),
                        ])
                          ProcessManagerWorkCard(
                            key: ValueKey(state.id),
                            item: item(
                              state.id,
                              state.status,
                              quality: state.status == 'IN_PROGRESS',
                            ),
                            repository: repository,
                            service: UnsupportedNfcService(),
                            enabled: true,
                            revision: 0,
                            onRetrieve: null,
                            onChanged: () async {},
                            onBusyChanged: (_) {},
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final styleMaterials = find.descendant(
            of: find.byType(StyleOverviewCard),
            matching: find.byType(Material),
          );
          expect(
            tester.getBottomLeft(styleMaterials.first).dy -
                tester.getBottomLeft(styleMaterials.last).dy,
            closeTo(12, 0.1),
          );
          final styleHeight = tester
              .getSize(
                find.descendant(
                  of: find.byType(StyleOverviewCard),
                  matching: find.byType(Card),
                ),
              )
              .height;
          final style = find.byType(StyleOverviewCard);
          final header = tester.getRect(
            find.descendant(of: style, matching: find.byType(LayoutBuilder)),
          );
          final metrics = tester.getRect(
            find.descendant(of: style, matching: find.byType(IntrinsicHeight)),
          );
          final action = tester.getRect(styleMaterials.last);
          expect(metrics.top - header.bottom, closeTo(12, 0.1));
          expect(action.top - metrics.bottom, closeTo(12, 0.1));
          final lotBaselineHeight =
              ProductionCardLayout.height(tester.element(style), width - 32) +
              AppTheme.listItemGap;
          expect(styleHeight, lessThan(lotBaselineHeight));
          for (final card in find.byType(LotCardFrame).evaluate()) {
            final frame = card.widget as LotCardFrame;
            expect(
              tester
                  .getSize(
                    find.descendant(
                      of: find.byWidget(card.widget),
                      matching: find.byType(Card),
                    ),
                  )
                  .height,
              frame.displaysProcessFlow
                  ? frame.processingExecution?.startedAt != null
                        ? greaterThan(lotBaselineHeight)
                        : closeTo(lotBaselineHeight, 0.1)
                  : lessThan(lotBaselineHeight),
            );
            final scope = find.byWidget(card.widget);
            double gap(Finder parent) =>
                tester
                    .getTopLeft(
                      find.descendant(
                        of: parent,
                        matching: find.text('Quantity'),
                      ),
                    )
                    .dy -
                tester
                    .getBottomLeft(
                      find.descendant(
                        of: parent,
                        matching: find.text('Style 001'),
                      ),
                    )
                    .dy;
            expect(
              gap(scope),
              frame.processingExecution?.startedAt != null
                  ? greaterThan(gap(find.byKey(const ValueKey('sc-spacing'))))
                  : closeTo(gap(find.byKey(const ValueKey('sc-spacing'))), 0.1),
            );
            if (frame.processingExecution?.startedAt != null) {
              final timer = find.descendant(
                of: scope,
                matching: find.byType(LotProcessingTime),
              );
              final style = find.descendant(
                of: scope,
                matching: find.text('Style 001'),
              );
              final quantityLabel = find.descendant(
                of: scope,
                matching: find.text('Quantity'),
              );
              expect(
                tester.getTopLeft(timer).dy,
                greaterThan(tester.getBottomLeft(style).dy),
              );
              expect(
                tester.getBottomLeft(timer).dy,
                lessThan(tester.getTopLeft(quantityLabel).dy),
              );
            }
            Rect column(String key) => tester.getRect(
              find.descendant(of: scope, matching: find.byKey(ValueKey(key))),
            );
            final quantity = column('lot-quantity-column');
            final location = column('lot-location-column');
            expect(quantity.width, closeTo(location.width, 0.1));
            expect(
              location.left - quantity.right,
              closeTo(LotCardFrame.columnSpacing, 0.1),
            );
            if (frame.displaysProcessFlow && frame.showNextProcess) {
              final current = column('lot-current-process-column');
              final next = column('lot-next-process-column');
              final arrow = tester.getRect(
                find.descendant(
                  of: scope,
                  matching: find.byIcon(Icons.arrow_forward),
                ),
              );
              expect(current.width, closeTo(next.width, 0.1));
              expect(current.left, closeTo(quantity.left, 0.1));
              expect(next.left, closeTo(location.left, 0.1));
              expect(
                arrow.center.dx,
                closeTo((current.right + next.left) / 2, 0.1),
              );
              expect(
                arrow.left - current.right,
                closeTo(next.left - arrow.right, 0.1),
              );
            }
          }
          expect(find.byType(TextField), findsNothing);
          final linkedCard = find.byKey(const ValueKey('sc-linked-compact'));
          final unlinkedCard = find.byKey(const ValueKey('sc-spacing'));
          double surfaceHeight(Finder card) => tester
              .getSize(find.descendant(of: card, matching: find.byType(Card)))
              .height;
          expect(
            surfaceHeight(unlinkedCard) - surfaceHeight(linkedCard),
            closeTo(48 + LotCardFrame.sectionSpacing, 0.1),
          );
          expect(
            find.descendant(
              of: linkedCard,
              matching: find.byType(FilledButton),
            ),
            findsNothing,
          );
          final finalCard = find.byKey(const ValueKey('006'));
          expect(
            find.descendant(of: finalCard, matching: find.text('Next process')),
            findsNothing,
          );
          expect(
            find.descendant(
              of: finalCard,
              matching: find.byIcon(Icons.arrow_forward),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: finalCard,
              matching: find.text('Current process'),
            ),
            findsOneWidget,
          );
          expect(api.requests, isEmpty);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
}
