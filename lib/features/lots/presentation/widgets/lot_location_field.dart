import 'package:material_ui/material_ui.dart';
import '../../../../app/app_theme.dart';
import '../../../../app/formatters/status_label.dart';
import '../../../../l10n/generated/app_localizations.dart';

class LotLocationField extends StatelessWidget {
  const LotLocationField({
    required this.locationType,
    this.locationName,
    this.compact = false,
    super.key,
  });
  final String? locationType;
  final String? locationName;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    final type = locationType?.trim() ?? '';
    final name = locationName?.trim() ?? '';
    final location = type == 'STORAGE' && name.isNotEmpty
        ? labels.storageUnitLocation(name)
        : name.isNotEmpty
        ? name
        : type.isEmpty
        ? labels.notProvided
        : statusLabel(type, labels);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.location_on_outlined,
          size: compact ? 17 : 20,
          color: AppColors.textSecondary,
        ),
        SizedBox(width: compact ? 7 : 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                labels.currentLocationTitle,
                maxLines: compact ? 1 : null,
                overflow: compact ? TextOverflow.ellipsis : null,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.textSecondary,
                  fontSize: compact ? 10 : null,
                  height: compact ? 1.15 : null,
                ),
              ),
              const SizedBox(height: 2),
              Tooltip(
                message: location,
                child: Text(
                  location,
                  maxLines: compact ? 1 : null,
                  overflow: compact ? TextOverflow.ellipsis : null,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: AppColors.secondaryActionBackground,
                    fontWeight: FontWeight.w700,
                    fontSize: compact ? 14 : null,
                    height: compact ? 1.2 : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
