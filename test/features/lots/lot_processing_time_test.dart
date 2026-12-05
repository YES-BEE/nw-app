import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/app/app_theme.dart';
import 'package:nw_pad/features/lots/domain/process_execution.dart';
import 'package:nw_pad/features/lots/presentation/widgets/lot_processing_time.dart';
import 'package:nw_pad/features/lots/presentation/widgets/process_manager_dispatch_card.dart';
import 'package:nw_pad/features/notifications/domain/app_notification.dart';
import 'package:nw_pad/features/notifications/domain/notification_route.dart';
import '../../support/test_app.dart';

void main() {
  final start = DateTime.utc(2026, 11, 27, 10);
  ProcessExecution execution(String id, String status, {DateTime? end}) =>
      ProcessExecution(
        id: id,
        name: 'Washing',
        status: status,
        nfcMode: 'PROCESS',
        quality: false,
        startedAt: start,
        completedAt: end,
      );

  test('time belongs to the exact current execution', () {
    final active = execution('current', 'PAUSED');
    final item = AppNotification(
      id: 'notification',
      lotStatus: 'IN_PROCESS',
      currentProcess: const NotificationProcess(executionId: 'current'),
      processes: [
        execution('previous', 'COMPLETED', end: start),
        active,
      ],
    );
    expect(item.processingTimeExecution, same(active));
    expect(
      AppNotification(
        id: 'other-manager',
        lotStatus: 'IN_PROCESS',
        currentProcess: const NotificationProcess(executionId: 'unowned'),
        processes: [active],
      ).processingTimeExecution,
      isNull,
    );
  });

  testWidgets('completed card shows the final duration including pauses', (
    tester,
  ) async {
    final latest = execution(
      'latest',
      'COMPLETED',
      end: start.add(const Duration(minutes: 60)),
    );
    final item = AppNotification(
      id: 'notification',
      lotNumber: 'LOT-001',
      styleNumber: 'Style 001',
      lotStatus: 'READY_FOR_DISPATCH',
      processes: [
        execution('previous', 'COMPLETED', end: start),
        latest,
      ],
    );
    expect(item.processingTimeExecution, same(latest));
    await tester.pumpWidget(
      TestApp(
        theme: AppTheme.standard,
        home: Scaffold(
          body: ProcessManagerDispatchCard(
            item: item,
            onDispatch: null,
            onLink: null,
          ),
        ),
      ),
    );
    expect(find.text('01:00:00'), findsOneWidget);
    expect(
      find.byTooltip('Processing time (includes pauses): 01:00:00'),
      findsOneWidget,
    );
    await tester.pump(const Duration(minutes: 5));
    expect(find.text('01:00:00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('live timer stops at the backend completion timestamp', (
    tester,
  ) async {
    final started = DateTime.now().subtract(const Duration(minutes: 20));
    Future<void> mount(DateTime? completed) => tester.pumpWidget(
      TestApp(
        home: Scaffold(
          body: LotProcessingTime(startedAt: started, completedAt: completed),
        ),
      ),
    );
    await mount(null);
    expect(find.textContaining('00:20:'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await mount(started.add(const Duration(minutes: 30)));
    expect(find.text('00:30:00'), findsOneWidget);
    await tester.pump(const Duration(minutes: 2));
    expect(find.text('00:30:00'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
