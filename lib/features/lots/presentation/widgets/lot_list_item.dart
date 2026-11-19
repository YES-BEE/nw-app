import '../../../../l10n/generated/app_localizations.dart';
import '../../domain/lot.dart';

import 'package:material_ui/material_ui.dart';

import '../../../../app/app_theme.dart';
import '../../../../app/formatters/status_label.dart';

class LotListItem extends StatelessWidget {
  const LotListItem({required this.lot, this.onLink, super.key});

  final Lot lot;
  final VoidCallback? onLink;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final number = lot.number;
    final location = lot.currentLocation;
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
                location.isEmpty
                    ? AppLocalizations.of(context).notProvided
                    : statusLabel(location, AppLocalizations.of(context)),
              ),
              style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: AppTheme.navyButtonStyle,
              onPressed: lot.canLink ? onLink : null,
              icon: Icon(lot.linked ? Icons.link : Icons.add_link),
              label: Text(
                lot.linked
                    ? AppLocalizations.of(context).trolleyAlreadyLinkedLabel
                    : AppLocalizations.of(context).linkTrolley,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
