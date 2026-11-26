import 'package:material_ui/material_ui.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../notifications/domain/app_notification.dart';
import 'lot_card_frame.dart';
import 'lot_workflow_actions.dart';
import 'lot_location_field.dart';
import 'notification_lot_metadata.dart';

class ProcessManagerDispatchCard extends StatelessWidget {
  const ProcessManagerDispatchCard({
    required this.item,
    required this.onDispatch,
    required this.onLink,
    this.dispatching = false,
    super.key,
  });
  final AppNotification item;
  final VoidCallback? onDispatch;
  final VoidCallback? onLink;
  final bool dispatching;

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return LotCardFrame(
      number: item.lotNumber!,
      children: [
        if (item.styleNumber case final style? when style.isNotEmpty) ...[
          Text(labels.incomingStyleLabel(style), style: text.bodyMedium),
          const SizedBox(height: 4),
        ],
        Text(
          labels.statusLabel(labels.statusReadyForDispatch),
          style: text.bodyMedium,
        ),
        NotificationLotMetadata(item: item),
        const SizedBox(height: 12),
        LotLocationField(
          locationType: item.locationType,
          locationName: item.locationName,
        ),
        const SizedBox(height: 12),
        LotDispatchActions(
          linked: item.trolleyId != null,
          onLink: onLink,
          onDispatch: onDispatch,
          dispatching: dispatching,
        ),
      ],
    );
  }
}
