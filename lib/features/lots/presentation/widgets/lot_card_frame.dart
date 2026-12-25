import '../../../../core/data/quantity.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../app/app_theme.dart';
import '../../../../app/widgets/production_card_layout.dart';
import '../../../../l10n/generated/app_localizations.dart';
import 'lot_card_stage.dart';
import 'lot_location_field.dart';
import 'lot_processing_time.dart';
import '../../domain/process_execution.dart';

/// Shared lot surface that contracts when no process section is displayed.
class LotCardFrame extends StatelessWidget {
  const LotCardFrame({
    required this.number,
    required this.stage,
    required this.actions,
    this.styleNumber,
    this.quantity,
    this.quantityUnit,
    this.currentProcess,
    this.nextProcess,
    this.locationType,
    this.locationName,
    this.stageLabel,
    this.feedback,
    this.processingExecution,
    this.showProcessFlow = true,
    this.showNextProcess = true,
    this.compactFeedback = false,
    super.key,
  });
  static const sectionSpacing = ProductionCardLayout.lotSectionSpacing;
  static const columnSpacing = 32.0;
  static const columnInset = 10.0;
  static const processingTimePadding = EdgeInsets.fromLTRB(
    columnInset,
    16,
    columnInset,
    8,
  );

  final String number;
  final String? styleNumber;
  final num? quantity;
  final String? quantityUnit;
  final LotCardStage stage;
  final String? stageLabel;
  final String? currentProcess;
  final String? nextProcess;
  final String? locationType;
  final String? locationName;
  final Widget? actions;
  final Widget? feedback;
  final ProcessExecution? processingExecution;
  final bool showProcessFlow;
  final bool showNextProcess;
  final bool compactFeedback;
  bool get displaysProcessFlow =>
      showProcessFlow &&
      ((currentProcess?.trim().isNotEmpty ?? false) ||
          (showNextProcess && (nextProcess?.trim().isNotEmpty ?? false)));

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final color = stage.color;
    final label = stageLabel ?? stage.label(labels);
    final compact =
        !displaysProcessFlow && (feedback == null || compactFeedback);
    final startedAt = processingExecution?.startedAt;
    Widget fillBody(Widget child) => compact ? child : Expanded(child: child);
    Widget process(
      String caption,
      String? value,
      Color ink,
      IconData icon,
      String slot,
    ) => Expanded(
      key: ValueKey(slot),
      child: Row(
        children: [
          SizedBox(width: 17, child: Icon(icon, size: 12, color: ink)),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(
                    fontSize: 10,
                    height: 1.15,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Tooltip(
                  message: value ?? labels.notProvided,
                  child: Text(
                    value ?? labels.notProvided,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium?.copyWith(
                      fontSize: 13,
                      height: 1.2,
                      color: ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final Widget middle =
        feedback ??
        (displaysProcessFlow
            ? Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: columnInset,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    process(
                      labels.lotCurrentProcessTitle,
                      currentProcess,
                      const Color(0xFF1D4ED8),
                      Icons.settings_outlined,
                      'lot-current-process-column',
                    ),
                    if (showNextProcess) ...[
                      const SizedBox(
                        width: columnSpacing,
                        child: Icon(
                          Icons.arrow_forward,
                          size: 17,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      process(
                        labels.lotNextProcessTitle,
                        nextProcess,
                        const Color(0xFF0F766E),
                        Icons.route_outlined,
                        'lot-next-process-column',
                      ),
                    ],
                  ],
                ),
              )
            : const SizedBox());
    return LayoutBuilder(
      builder: (context, constraints) => Card(
        color: AppColors.paper,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: AppTheme.listItemGap),
        shape: const RoundedRectangleBorder(borderRadius: AppTheme.radius),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: compact
              ? null
              : ProductionCardLayout.height(context, constraints.maxWidth) +
                    (startedAt == null
                        ? 0
                        : LotProcessingTime.lineHeight(context) +
                              processingTimePadding.vertical),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(height: 4, color: color),
              fillBody(
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.09),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.inventory_2_outlined,
                              size: 21,
                              color: color,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Tooltip(
                                  message: number,
                                  child: Text(
                                    number,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.titleMedium?.copyWith(
                                      fontSize: 16,
                                      height: 1.2,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (styleNumber case final style?)
                                  Tooltip(
                                    message: style,
                                    child: Text(
                                      style,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.bodySmall?.copyWith(
                                        fontSize: 12,
                                        height: 1.2,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: constraints.maxWidth * 0.29,
                            ),
                            child: Tooltip(
                              message: label,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                child: Text(
                                  label,
                                  maxLines: 2,
                                  textAlign: TextAlign.center,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.labelSmall?.copyWith(
                                    fontSize: 10,
                                    height: 1.15,
                                    fontWeight: FontWeight.w600,
                                    color: color,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (startedAt != null)
                        Padding(
                          padding: processingTimePadding,
                          child: LotProcessingTime(
                            startedAt: startedAt,
                            completedAt: processingExecution?.completedAt,
                          ),
                        ),
                      const SizedBox(height: sectionSpacing),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: columnInset,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              key: const ValueKey('lot-quantity-column'),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.scale_outlined,
                                    size: 17,
                                    color: AppColors.quantityIcon,
                                  ),
                                  const SizedBox(width: 7),
                                  Flexible(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          labels.lotQuantityTitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: text.bodySmall?.copyWith(
                                            fontSize: 10,
                                            height: 1.15,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                        Text(
                                          quantity == null
                                              ? labels.notProvided
                                              : quantityLabel(
                                                  quantity,
                                                  quantityUnit,
                                                ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: text.bodyMedium?.copyWith(
                                            fontSize: 14,
                                            height: 1.2,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: columnSpacing),
                            Expanded(
                              key: const ValueKey('lot-location-column'),
                              child: LotLocationField(
                                locationType: locationType,
                                locationName: locationName,
                                compact: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (compact && feedback != null) ...[
                        const SizedBox(height: sectionSpacing),
                        feedback!,
                      ],
                      if (!compact) ...[
                        const SizedBox(height: sectionSpacing),
                        Expanded(
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: middle,
                          ),
                        ),
                      ],
                      if (actions != null) ...[
                        const SizedBox(height: sectionSpacing),
                        SizedBox(height: 48, child: actions),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
