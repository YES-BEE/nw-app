import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../../app/app_theme.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Wall-clock time from backend execution timestamps, including pauses.
class LotProcessingTime extends StatefulWidget {
  const LotProcessingTime({
    required this.startedAt,
    this.completedAt,
    super.key,
  });

  final DateTime startedAt;
  final DateTime? completedAt;

  static TextStyle _style(BuildContext context) => Theme.of(context)
      .textTheme
      .bodySmall!
      .copyWith(fontSize: 12, height: 1.2, color: AppColors.textSecondary);

  static double lineHeight(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: 'Ag', style: _style(context)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final height = painter.height < 16 ? 16.0 : painter.height;
    painter.dispose();
    return height;
  }

  @override
  State<LotProcessingTime> createState() => _LotProcessingTimeState();
}

class _LotProcessingTimeState extends State<LotProcessingTime> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _updateTimer();
  }

  @override
  void didUpdateWidget(covariant LotProcessingTime oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.completedAt != widget.completedAt) _updateTimer();
  }

  void _updateTimer() {
    _timer?.cancel();
    if (widget.completedAt == null) {
      _timer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = (widget.completedAt ?? DateTime.now()).difference(
      widget.startedAt,
    );
    final seconds = elapsed.isNegative ? 0 : elapsed.inSeconds;
    String digits(int value) => value.toString().padLeft(2, '0');
    final duration =
        '${digits(seconds ~/ 3600)}:'
        '${digits(seconds ~/ 60 % 60)}:${digits(seconds % 60)}';
    return Tooltip(
      message: AppLocalizations.of(context).lotProcessingTime(duration),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.timer_outlined,
            size: 16,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              AppLocalizations.of(context).lotProcessingTimeTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: LotProcessingTime._style(context),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              duration,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: LotProcessingTime._style(
                context,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
