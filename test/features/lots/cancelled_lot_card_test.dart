import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nw_pad/features/lots/domain/lot.dart';
import 'package:nw_pad/features/lots/presentation/widgets/lot_list_item.dart';
import '../../support/test_app.dart';

void main() {
  testWidgets(
    'cancelled preparation card keeps its reason and resource without actions',
    (tester) async {
      await tester.pumpWidget(
        TestApp(
          home: Scaffold(
            body: LotListItem(
              lot: const Lot(
                id: 'cancelled',
                number: 'CANCELLED-01',
                status: 'CANCELLED',
                trolleyId: 'trolley',
                trolleyCode: 'Trolley 01',
                quantity: 10,
                quantityUnit: 'KG',
                cancellationReason: 'Customer order withdrawn',
              ),
              styleNumber: 'STYLE-01',
              dispatchOnLink: true,
              onLink: () => fail('Cancelled lot cannot link'),
              onReassign: () => fail('Cancelled lot cannot reassign'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('CANCELLED-01'), findsOneWidget);
      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.textContaining('Customer order withdrawn'), findsOneWidget);
      expect(find.text('Trolley 01'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
