import '../domain/trolley_link_failure.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../nfc/presentation/scan_processing.dart';
import 'trolley_link_messages.dart';

import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../../nfc/domain/nfc_service.dart';
import '../../nfc/presentation/scan_sheet.dart';
import '../data/trolley_link_repository.dart';

class TrolleyScanSheet extends StatelessWidget {
  const TrolleyScanSheet({
    required this.service,
    required this.repository,
    required this.lotId,
    required this.lotNumber,
    super.key,
  });
  final NfcService service;
  final TrolleyLinkRepository repository;
  final String lotId;
  final String lotNumber;

  @override
  Widget build(BuildContext context) => Theme(
    data: AppTheme.standard,
    child: ScanSheet(
      service: service,
      title: AppLocalizations.of(context).linkTrolleyTo(lotNumber),
      autoStart: true,
      processingLabel: AppLocalizations.of(context).linkingTrolley,
      processResult: (scan) async {
        final strings = AppLocalizations.of(context);
        try {
          final lot = await repository.link(lotId: lotId, uid: scan.identifier);
          if (context.mounted) Navigator.pop(context, lot);
          return strings.trolleyLinkSucceeded;
        } on TrolleyLinkFailure catch (error) {
          throw ScanProcessingFailure(error.localize(strings));
        }
      },
    ),
  );
}
