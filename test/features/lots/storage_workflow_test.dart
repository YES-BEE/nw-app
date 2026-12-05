import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/core/network/api_failure.dart';
import 'package:nw_pad/features/lots/data/lot_receiving_repository.dart';
import 'package:nw_pad/features/lots/data/storage_retrieval_repository.dart';
import 'package:nw_pad/features/lots/domain/lot.dart';
import 'package:nw_pad/features/lots/presentation/lot_receiving_page.dart';
import 'package:nw_pad/features/lots/presentation/storage_retrieval_page.dart';
import 'package:nw_pad/features/lots/presentation/widgets/lot_list_item.dart';

import '../../support/storage_fakes.dart';
import '../../support/test_app.dart';

Future<void> advanceScan(
  WidgetTester tester,
  StorageNfcFake nfc,
  String uid,
) async {
  nfc.detect(uid);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}

Future<void> openRetrieval(
  WidgetTester tester,
  StorageApiFake api,
  StorageNfcFake nfc,
) async {
  await tester.binding.setSurfaceSize(const Size(390, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    TestApp(
      home: LotReceivingPage(
        repository: LotReceivingRepository(api.client),
        storageRepository: StorageRetrievalRepository(api.client),
        service: nfc,
        onLogout: () {},
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Retrieve from storage'));
  await tester.pumpAndSettle();
  expect(find.byType(StorageRetrievalPage), findsOneWidget);
  await tester.tap(find.text('Scan unit and retrieve'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets(
    'given a stored lot, the card shows its Storage Unit instead of a Station',
    (tester) async {
      await tester.pumpWidget(
        const TestApp(
          home: Scaffold(
            body: LotListItem(
              lot: Lot(
                id: 'lot-1',
                status: 'IN_STORAGE',
                currentLocation: 'STORAGE',
                storageUnitCode: 'SU-001',
              ),
            ),
          ),
        ),
      );
      expect(
        find.text('Current location: Storage Unit SU-001'),
        findsOneWidget,
      );
      expect(find.text('Current location: Storage'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'given a valid unit and trolley, confirms retrieval only after the server responds',
    (tester) async {
      final api = StorageApiFake()
        ..retrievalGate = Completer<Map<String, Object?>>();
      addTearDown(() {
        if (!api.retrievalGate!.isCompleted) {
          api.retrievalGate!.complete({'retrieved': false});
        }
      });
      final nfc = StorageNfcFake();
      await openRetrieval(tester, api, nfc);
      await advanceScan(tester, nfc, 'unit');
      expect(find.text('Scan an available trolley tag'), findsOneWidget);
      expect(api.retrievals, 0);
      await advanceScan(tester, nfc, 'trolley');
      expect(api.retrievals, 1);
      expect(find.textContaining('The unit is now empty.'), findsNothing);
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is IconButton && widget.tooltip == 'Close scanner',
              ),
            )
            .onPressed,
        isNull,
      );
      api.retrievalGate!.complete({
        'retrieved': true,
        'lotId': 'lot-1',
        'trolleyId': 'trolley-1',
      });
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Lot L-100 retrieved from Storage Unit SU-001. The unit is now empty.',
        ),
        findsOneWidget,
      );
      expect(find.text('Scan unit and retrieve'), findsOneWidget);
      expect(api.occupied, isFalse);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'given a hidden occupancy, never offers the other operator lot or sends retrieval',
    (tester) async {
      final api = StorageApiFake()..visible = false;
      final nfc = StorageNfcFake();
      await openRetrieval(tester, api, nfc);
      await advanceScan(tester, nfc, 'unit');
      expect(
        find.text(
          'You are not authorized to receive this lot or use this destination.',
        ),
        findsOneWidget,
      );
      expect(api.retrievals, 0);
      expect(find.text('Scan an available trolley tag'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );

  testWidgets(
    'given an occupied trolley conflict, preserves the stored lot and offers a retry',
    (tester) async {
      final api = StorageApiFake()
        ..retrievalFailure = const ApiFailure(
          ApiFailureKind.request,
          code: 'TROLLEY_OCCUPIED',
          status: 409,
        );
      final nfc = StorageNfcFake();
      await openRetrieval(tester, api, nfc);
      await advanceScan(tester, nfc, 'unit');
      await advanceScan(tester, nfc, 'trolley');
      expect(
        find.text('Trolley is already linked to another lot.'),
        findsOneWidget,
      );
      expect(api.occupied, isTrue);
      expect(find.textContaining('The unit is now empty.'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );

  testWidgets(
    'given an occupied-unit placement conflict, keeps the incoming lot and explains the conflict',
    (tester) async {
      final api = StorageApiFake()
        ..placementFailure = const ApiFailure(
          ApiFailureKind.request,
          code: 'STORAGE_UNIT_OCCUPIED',
          status: 409,
        );
      final nfc = StorageNfcFake();
      await tester.pumpWidget(
        TestApp(
          home: LotReceivingPage(
            repository: LotReceivingRepository(api.client),
            storageRepository: StorageRetrievalRepository(api.client),
            service: nfc,
            onLogout: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accept and place'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await advanceScan(tester, nfc, 'incoming-trolley');
      await advanceScan(tester, nfc, 'unit');
      expect(
        find.text('This Storage Unit is occupied. Select an empty unit.'),
        findsOneWidget,
      );
      expect(api.placements, 1);
      expect(find.text('Lot received and trolley released.'), findsNothing);
      await tester.tap(find.byTooltip('Close scanner'));
      await tester.pumpAndSettle();
      expect(find.text('L-100'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
