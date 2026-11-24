import 'package:material_ui/material_ui.dart';
import '../../../../app/app_theme.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../domain/incoming_lot.dart';
import 'lot_card_frame.dart';
import 'lot_workflow_actions.dart';
import 'lot_location_field.dart';

class IncomingLotCard extends StatelessWidget {
  const IncomingLotCard({
    required this.lot,
    required this.onReceive,
    required this.locationType,
    this.locationName,
    this.receiving = false,
    super.key,
  });
  final IncomingLot lot;
  final String? locationType;
  final String? locationName;
  final VoidCallback? onReceive;
  final bool receiving;

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return LotCardFrame(
      number: lot.number,
      children: [
        if (lot.styleNumber case final style? when style.isNotEmpty) ...[
          Text(labels.incomingStyleLabel(style), style: text.bodyMedium),
          const SizedBox(height: 4),
        ],
        Text(
          labels.statusLabel(labels.statusDispatched),
          style: text.bodyMedium,
        ),
        const SizedBox(height: 4),
        Text(
          labels.incomingDestination(lot.station),
          style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        LotLocationField(
          locationType: locationType,
          locationName: locationName,
        ),
        const SizedBox(height: 12),
        LotReceiveButton(onReceive: onReceive, receiving: receiving),
      ],
    );
  }
}
