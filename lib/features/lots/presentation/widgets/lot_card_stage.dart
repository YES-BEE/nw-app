import 'package:material_ui/material_ui.dart';
import '../../../../app/app_theme.dart';
import '../../../../app/formatters/status_label.dart';
import '../../../../l10n/generated/app_localizations.dart';

enum LotCardStage {
  incoming,
  ready,
  running,
  paused,
  blocked,
  storage,
  dispatch,
  linked,
  cancelled;

  Color get color => switch (this) {
    incoming => const Color(0xFF2563EB),
    ready => const Color(0xFF0D9488),
    running => const Color(0xFF2563EB),
    paused => const Color(0xFFD97706),
    blocked => const Color(0xFFDC2626),
    storage => const Color(0xFF7C3AED),
    dispatch || linked => AppColors.dispatchBackground,
    cancelled => const Color(0xFF64748B),
  };

  String label(AppLocalizations text) => switch (this) {
    incoming => text.lotAwaitingAcceptance,
    ready => text.lotReadyToStart,
    running => text.lotInProgress,
    paused => statusLabel('PAUSED', text),
    blocked => statusLabel('BLOCKED', text),
    storage => statusLabel('IN_STORAGE', text),
    dispatch => text.statusReadyForDispatch,
    linked => text.trolleyAlreadyLinkedLabel,
    cancelled => text.statusCancelled,
  };
}

ButtonStyle lotActionStyle(
  Color background, {
  Color foreground = Colors.white,
}) => FilledButton.styleFrom(
  minimumSize: const Size(0, 48),
  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  backgroundColor: background,
  foregroundColor: foreground,
  disabledBackgroundColor: background.withValues(alpha: 0.65),
  disabledForegroundColor: foreground.withValues(alpha: 0.75),
  side: BorderSide.none,
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
);
