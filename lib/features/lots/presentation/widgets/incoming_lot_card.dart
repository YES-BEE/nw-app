import 'package:material_ui/material_ui.dart';
import '../../domain/incoming_lot.dart';
import 'lot_card_frame.dart';
import 'lot_card_stage.dart';
import 'lot_workflow_actions.dart';
import '../../../notifications/domain/app_notification.dart';

class IncomingLotCard extends StatelessWidget {
  const IncomingLotCard({
    required this.lot,
    required this.onReceive,
    required this.locationType,
    this.locationName,
    this.receiving = false,
    this.details,
    super.key,
  });
  final IncomingLot lot;
  final String? locationType;
  final String? locationName;
  final VoidCallback? onReceive;
  final bool receiving;
  final AppNotification? details;

  @override
  Widget build(BuildContext context) {
    return LotCardFrame(
      number: lot.number,
      styleNumber: lot.styleNumber,
      quantity: details?.quantity,
      quantityUnit: details?.quantityUnit,
      stage: LotCardStage.incoming,
      currentProcess: details?.currentProcess.name,
      nextProcess: details?.nextProcess.name,
      showNextProcess: details?.hasNextProcess == true,
      locationType: locationType,
      locationName: locationName,
      actions: LotReceiveButton(onReceive: onReceive, receiving: receiving),
    );
  }
}
