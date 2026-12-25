import 'lot_card_frame.dart';
import 'cancelled_lot_card.dart';
import 'lot_card_stage.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../domain/lot.dart';

import 'package:material_ui/material_ui.dart';

import '../../../../app/app_theme.dart';
import '../../../../app/formatters/status_label.dart';

class LotListItem extends StatelessWidget {
  const LotListItem({
    required this.lot,
    this.styleNumber,
    this.onLink,
    this.onReassign,
    this.dispatchOnLink = false,
    super.key,
  });

  final Lot lot;
  final String? styleNumber;
  final VoidCallback? onLink;
  final VoidCallback? onReassign;
  final bool dispatchOnLink;

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    if (lot.status == 'CANCELLED') {
      return CancelledLotCard(
        number: lot.number,
        styleNumber: styleNumber,
        quantity: lot.quantity,
        quantityUnit: lot.quantityUnit,
        locationType: lot.linked ? 'TROLLEY' : lot.currentLocation,
        locationName: lot.linked
            ? lot.trolleyCode ?? lot.currentLocationName
            : lot.currentLocationName,
        reason: lot.cancellationReason,
      );
    }
    return LotCardFrame(
      number: lot.number,
      styleNumber: styleNumber,
      quantity: lot.quantity,
      quantityUnit: lot.quantityUnit,
      stage: lot.status == 'DISPATCHED'
          ? LotCardStage.linked
          : LotCardStage.ready,
      stageLabel: statusLabel(lot.status, labels),
      locationType: lot.linked ? 'TROLLEY' : lot.currentLocation,
      locationName: lot.linked
          ? lot.trolleyCode ?? lot.currentLocationName
          : lot.currentLocationName,
      showProcessFlow: false,
      actions: lot.canReassign && onReassign != null
          ? FilledButton.icon(
              style: lotActionStyle(AppColors.secondaryActionBackground),
              onPressed: onReassign,
              icon: const Icon(Icons.swap_horiz, size: 19),
              label: Text(
                labels.reassignTrolley,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            )
          : !lot.linked
          ? FilledButton.icon(
              style: lotActionStyle(AppColors.secondaryActionBackground),
              onPressed: lot.canLink ? onLink : null,
              icon: const Icon(Icons.add_link, size: 19),
              label: Text(
                dispatchOnLink
                    ? labels.linkTrolleyAndDispatch
                    : labels.linkTrolley,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            )
          : null,
    );
  }
}
