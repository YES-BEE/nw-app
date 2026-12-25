import 'package:material_ui/material_ui.dart';
import '../../../../l10n/generated/app_localizations.dart';
import 'lot_card_frame.dart';
import 'lot_card_stage.dart';

/// Historical visibility with no operational or administration actions on PAD.
class CancelledLotCard extends StatelessWidget {
  const CancelledLotCard({
    required this.number,
    this.styleNumber,
    this.quantity,
    this.quantityUnit,
    this.locationType,
    this.locationName,
    this.reason,
    super.key,
  });
  final String number;
  final String? styleNumber;
  final num? quantity;
  final String? quantityUnit;
  final String? locationType;
  final String? locationName;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    return LotCardFrame(
      number: number,
      styleNumber: styleNumber,
      quantity: quantity,
      quantityUnit: quantityUnit,
      locationType: locationType,
      locationName: locationName,
      stage: LotCardStage.cancelled,
      actions: null,
      showProcessFlow: false,
      compactFeedback: true,
      feedback: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (reason?.trim().isNotEmpty ?? false) ...[
            Tooltip(
              message: reason!,
              child: Text(
                '${labels.cancellationReason}: $reason',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
