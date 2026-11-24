import 'lot_card_frame.dart';
import 'lot_location_field.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../domain/lot.dart';

import 'package:material_ui/material_ui.dart';

import '../../../../app/app_theme.dart';
import '../../../../app/formatters/status_label.dart';

class LotListItem extends StatelessWidget {
  const LotListItem({
    required this.lot,
    this.onLink,
    this.onDelink,
    this.onDispatch,
    this.dispatching = false,
    super.key,
  });

  final Lot lot;
  final VoidCallback? onLink;
  final VoidCallback? onDelink;
  final VoidCallback? onDispatch;
  final bool dispatching;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final number = lot.number;
    final location = lot.currentLocation;
    final trolley = lot.trolleyCode;
    const linkedColor = AppColors.plannedLotsIcon;
    return LotCardFrame(
      number: number,
      badge: lot.linked
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Color.alphaBlend(
                  linkedColor.withValues(alpha: 0.16),
                  AppColors.paper,
                ),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 5,
                    height: 5,
                    decoration: const BoxDecoration(
                      color: linkedColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    AppLocalizations.of(context).trolleyAlreadyLinkedLabel,
                    style: text.labelSmall?.copyWith(
                      color: linkedColor,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            )
          : null,
      children: [
        Text(
          AppLocalizations.of(
            context,
          ).quantityLabel(lot.quantity == null ? '—' : '${lot.quantity} kg'),
          style: text.bodyMedium,
        ),
        const SizedBox(height: 4),
        Text(
          AppLocalizations.of(
            context,
          ).statusLabel(statusLabel(lot.status, AppLocalizations.of(context))),
          style: text.bodyMedium,
        ),
        const SizedBox(height: 8),
        LotLocationField(
          locationType: location,
          locationName: lot.currentLocationName,
        ),
        if (lot.linked && trolley != null && trolley.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            AppLocalizations.of(context).lotTrolleyLabel(trolley),
            style: text.bodyMedium,
          ),
        ],
        if (!lot.linked || lot.canDelink) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            style: AppTheme.navyButtonStyle,
            onPressed: lot.linked ? onDelink : (lot.canLink ? onLink : null),
            icon: Icon(lot.linked ? Icons.link_off : Icons.add_link),
            label: Text(
              lot.linked
                  ? AppLocalizations.of(context).delinkTrolley
                  : AppLocalizations.of(context).linkTrolley,
            ),
          ),
        ],
        if (lot.canDispatch || dispatching) ...[
          const SizedBox(height: 8),
          FilledButton.icon(
            style: AppTheme.dispatchButtonStyle,
            onPressed: dispatching ? null : onDispatch,
            icon: dispatching
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.dispatchForeground,
                    ),
                  )
                : const Icon(Icons.local_shipping_outlined),
            label: Text(
              dispatching
                  ? AppLocalizations.of(context).dispatchingLot
                  : AppLocalizations.of(context).dispatchLot,
            ),
          ),
        ],
      ],
    );
  }
}
