import 'package:material_ui/material_ui.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../notifications/domain/app_notification.dart';

/// Optional payload details. Route/progress snapshots are shown only while their
/// version still matches the live lot; stale snapshots never drive action buttons.
class NotificationLotMetadata extends StatelessWidget {
  const NotificationLotMetadata({required this.item, super.key});
  final AppNotification item;

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    String number(num value) => value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toString();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (item.quantity case final quantity?) ...[
          Text(
            labels.quantityLabel('${number(quantity)} kg'),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 4),
        ],
        if (item.snapshotIsCurrent && item.progressPercent != null) ...[
          Text(
            labels.notificationProgress(number(item.progressPercent!)),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
        ],
        if (item.snapshotIsCurrent && item.nextProcess.name != null) ...[
          Text(
            labels.notificationNextProcess(item.nextProcess.name!),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
        ],
      ],
    );
  }
}
