import '../../l10n/generated/app_localizations.dart';

String statusLabel(Object? value, AppLocalizations strings) {
  final words = value?.toString().trim() ?? '';
  if (words.isEmpty) return strings.unknownStatus;
  return switch (words) {
    'READY' => strings.statusReady,
    'DISPATCHED' => strings.statusDispatched,
    'AT_STATION' => strings.statusAtStation,
    'READY_FOR_DISPATCH' => strings.statusReadyForDispatch,
    'COMPLETED' => strings.statusCompleted,
    'CANCELLED' => strings.statusCancelled,
    'DRAFT' => strings.statusDraft,
    'RELEASED' => strings.statusReleased,
    'IN_PRODUCTION' => strings.statusInProduction,
    'PENDING' => strings.statusPending,
    'IN_PROGRESS' => strings.statusInProgress,
    'STORAGE' => strings.statusStorage,
    'PROCESS_AREA' => strings.statusProcessArea,
    'TROLLEY' => strings.statusTrolley,
    'IN_STORAGE' => strings.statusInStorage,
    _ =>
      words
          .split('_')
          .map(
            (word) => word.isEmpty
                ? ''
                : '${word[0]}${word.substring(1).toLowerCase()}',
          )
          .join(' '),
  };
}
