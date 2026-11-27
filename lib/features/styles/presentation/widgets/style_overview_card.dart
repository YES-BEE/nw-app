import '../../../../l10n/generated/app_localizations.dart';

import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/app_theme.dart';
import '../../../../app/widgets/production_card_layout.dart';

class StyleOverviewCard extends StatelessWidget {
  const StyleOverviewCard({
    required this.title,
    required this.releasedAt,
    required this.hasReleaseDate,
    required this.description,
    required this.lotCount,
    required this.totalQuantity,
    required this.status,
    required this.statusColor,
    this.onTap,
    super.key,
  });

  final String title;
  final DateTime? releasedAt;
  final bool hasReleaseDate;
  final String? description;
  final String lotCount;
  final String totalQuantity;
  final String status;
  final Color statusColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scaler = MediaQuery.textScalerOf(context);
    final titleStyle = text.titleMedium!.copyWith(
      color: AppColors.textPrimary,
      fontWeight: FontWeight.w700,
      height: 1.25,
    );
    final descriptionStyle = text.bodySmall!.copyWith(
      color: AppColors.textSecondary,
      height: 1.35,
    );
    final statusStyle = text.labelSmall!.copyWith(
      color: statusColor,
      fontWeight: FontWeight.w600,
      height: 1.3,
    );
    double height(TextStyle style) =>
        scaler.scale(style.fontSize!) * style.height!;
    final titleHeight = math.max(height(titleStyle), height(statusStyle) + 8);
    final descriptionHeight = height(descriptionStyle) * 2;
    final headerHeight = math.max(
      44.0,
      titleHeight + 3 + height(descriptionStyle) + 3 + descriptionHeight,
    );
    final releaseLabel = !hasReleaseDate
        ? AppLocalizations.of(context).notReleased
        : releasedAt == null
        ? AppLocalizations.of(context).releaseDateUnavailable
        : AppLocalizations.of(context).releasedDate(
            DateFormat(
              'dd MMM yyyy',
              Localizations.localeOf(context).toLanguageTag(),
            ).format(releasedAt!.toLocal()),
          );

    Widget badge(double maxWidth) => ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            statusColor.withValues(alpha: 0.16),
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
              decoration: BoxDecoration(
                color: statusColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Tooltip(
                message: status,
                child: Text(
                  status,
                  style: statusStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    Widget metric(IconData icon, String value, String label, Color iconColor) =>
        Row(
          children: [
            ExcludeSemantics(child: Icon(icon, size: 22, color: iconColor)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Tooltip(
                    message: value,
                    child: Text(
                      value,
                      style: text.titleMedium?.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    label,
                    style: descriptionStyle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        );

    return LayoutBuilder(
      builder: (context, constraints) => Card(
        color: AppColors.styleCardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: AppTheme.listItemGap),
        shape: const RoundedRectangleBorder(borderRadius: AppTheme.radius),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: ProductionCardLayout.height(context, constraints.maxWidth),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final stacked =
                          constraints.maxWidth < 280 || scaler.scale(14) > 18;
                      final header = SizedBox(
                        height: headerHeight,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.styleIconSurface,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const ExcludeSemantics(
                                child: Icon(
                                  Icons.style_outlined,
                                  size: 27,
                                  color: AppColors.styleIcon,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SizedBox(
                                    height: titleHeight,
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Tooltip(
                                            message: title,
                                            child: Text(
                                              title,
                                              style: titleStyle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ),
                                        if (!stacked) ...[
                                          const SizedBox(width: 6),
                                          badge(110),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  SizedBox(
                                    height: height(descriptionStyle),
                                    child: Text(
                                      releaseLabel,
                                      style: descriptionStyle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  SizedBox(
                                    height: descriptionHeight,
                                    child: description == null
                                        ? null
                                        : Tooltip(
                                            message: description,
                                            child: Text(
                                              description!,
                                              style: descriptionStyle,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (stacked) ...[
                            Align(
                              alignment: Alignment.centerRight,
                              child: badge(constraints.maxWidth),
                            ),
                            const SizedBox(height: 8),
                          ],
                          header,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  IntrinsicHeight(
                    child: Row(
                      children: [
                        Expanded(
                          child: metric(
                            Icons.layers_outlined,
                            lotCount,
                            AppLocalizations.of(context).plannedLots,
                            AppColors.plannedLotsIcon,
                          ),
                        ),
                        const VerticalDivider(
                          width: 24,
                          thickness: 1,
                          color: AppColors.inputBorder,
                        ),
                        Expanded(
                          child: metric(
                            Icons.inventory_2_outlined,
                            totalQuantity,
                            AppLocalizations.of(context).totalQuantity,
                            AppColors.quantityIcon,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Material(
                    color: AppColors.secondaryActionBackground,
                    surfaceTintColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: const BorderSide(color: AppColors.styleCardBorder),
                    ),
                    child: InkWell(
                      onTap: onTap,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.view_list_outlined,
                              color: AppColors.paper,
                              size: 22,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                AppLocalizations.of(context).viewLots,
                                style: text.labelLarge?.copyWith(
                                  color: AppColors.paper,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right,
                              color: AppColors.paper,
                              size: 22,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
