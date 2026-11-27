import 'package:material_ui/material_ui.dart';
import '../../../../app/app_theme.dart';
import '../../../../l10n/generated/app_localizations.dart';
import 'lot_card_stage.dart';

class LotReceiveButton extends StatelessWidget {
  const LotReceiveButton({
    required this.onReceive,
    this.receiving = false,
    super.key,
  });
  final VoidCallback? onReceive;
  final bool receiving;

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    return FilledButton.icon(
      style: lotActionStyle(LotCardStage.incoming.color),
      onPressed: receiving ? null : onReceive,
      icon: receiving
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.paper,
              ),
            )
          : const Icon(Icons.move_to_inbox_outlined),
      label: Text(receiving ? labels.receivingLot : labels.receiveAccept),
    );
  }
}

class LotDispatchActions extends StatelessWidget {
  const LotDispatchActions({
    required this.linked,
    required this.onDispatch,
    required this.onLink,
    this.dispatching = false,
    super.key,
  });
  final bool linked;
  final VoidCallback? onDispatch;
  final VoidCallback? onLink;
  final bool dispatching;

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!linked) ...[
          FilledButton.icon(
            style: lotActionStyle(AppColors.secondaryActionBackground),
            onPressed: onLink,
            icon: const Icon(Icons.nfc),
            label: Text(labels.linkTrolley),
          ),
        ],
        if (linked)
          FilledButton.icon(
            style: lotActionStyle(AppColors.dispatchBackground),
            onPressed: dispatching || !linked ? null : onDispatch,
            icon: dispatching
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.dispatchForeground,
                    ),
                  )
                : const Icon(Icons.local_shipping_outlined),
            label: Text(
              dispatching ? labels.dispatchingLot : labels.dispatchLot,
            ),
          ),
      ],
    );
  }
}
