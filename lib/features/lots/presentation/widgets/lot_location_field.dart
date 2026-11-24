import 'package:material_ui/material_ui.dart';
import '../../../../app/app_theme.dart';
import '../../../../app/formatters/status_label.dart';
import '../../../../l10n/generated/app_localizations.dart';

class LotLocationField extends StatelessWidget {
  const LotLocationField({
    required this.locationType,
    this.locationName,
    super.key,
  });
  final String? locationType;
  final String? locationName;

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    final type = locationType?.trim() ?? '';
    final name = locationName?.trim() ?? '';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.location_on_outlined,
          size: 20,
          color: AppColors.textSecondary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                labels.currentLocationTitle,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                name.isNotEmpty
                    ? name
                    : type.isEmpty
                    ? labels.notProvided
                    : statusLabel(type, labels),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppColors.secondaryActionBackground,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
