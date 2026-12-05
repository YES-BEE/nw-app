import '../../../../l10n/generated/app_localizations.dart';
import '../../domain/lot.dart';

import 'package:material_ui/material_ui.dart';

import '../../../../app/app_theme.dart';
import '../../../../app/formatters/status_label.dart';

class LotListItem extends StatelessWidget {
  const LotListItem({required this.lot, this.onLink, this.onDelink, super.key});

  final Lot lot;
  final VoidCallback? onLink;
  final VoidCallback? onDelink;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final number = lot.number;
    final location = lot.currentLocation;
    final trolley = lot.trolleyCode;
    const linkedColor = AppColors.plannedLotsIcon;
    return Card(
      color: AppColors.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: AppTheme.listItemGap),
      shape: const RoundedRectangleBorder(borderRadius: AppTheme.radius),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.inventory_2_outlined,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    number,
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (lot.linked) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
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
                          AppLocalizations.of(
                            context,
                          ).trolleyAlreadyLinkedLabel,
                          style: text.labelSmall?.copyWith(
                            color: linkedColor,
                            fontWeight: FontWeight.w600,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(
                context,
              ).quantityLabel(lot.quantity?.toString() ?? '—'),
              style: text.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              AppLocalizations.of(context).statusLabel(
                statusLabel(lot.status, AppLocalizations.of(context)),
              ),
              style: text.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              AppLocalizations.of(context).locationLabel(
                location == 'STORAGE' &&
                        (lot.storageUnitCode?.isNotEmpty ?? false)
                    ? AppLocalizations.of(
                        context,
                      ).storageUnitLocation(lot.storageUnitCode!)
                    : location.isEmpty
                    ? AppLocalizations.of(context).notProvided
                    : statusLabel(location, AppLocalizations.of(context)),
              ),
              style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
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
                onPressed: lot.linked
                    ? onDelink
                    : (lot.canLink ? onLink : null),
                icon: Icon(lot.linked ? Icons.link_off : Icons.add_link),
                label: Text(
                  lot.linked
                      ? AppLocalizations.of(context).delinkTrolley
                      : AppLocalizations.of(context).linkTrolley,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
