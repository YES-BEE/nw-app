import 'package:material_ui/material_ui.dart';
import '../../../notifications/domain/app_notification.dart';
import 'lot_card_frame.dart';
import 'lot_workflow_actions.dart';
import 'lot_card_stage.dart';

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
    return LotCardFrame(
      number: item.lotNumber!,
      styleNumber: item.styleNumber,
      quantity: item.quantity,
      quantityUnit: item.quantityUnit,
      stage: LotCardStage.dispatch,
      processingExecution: item.processingTimeExecution,
      currentProcess:
          item.currentProcess.name ?? item.processingTimeExecution?.name,
      nextProcess: item.nextProcess.name,
      showNextProcess: item.hasNextProcess,
      locationType: item.locationType,
      locationName: item.locationName,
      actions: LotDispatchActions(
        linked: item.trolleyId != null,
        onLink: onLink,
        onDispatch: onDispatch,
        dispatching: dispatching,
      ),
    );
  }
}
