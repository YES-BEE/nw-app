import 'package:material_ui/material_ui.dart';
import '../../../../app/app_theme.dart';
import '../../domain/nfc_service.dart';

class ScanFeedbackBanner extends StatelessWidget {
  const ScanFeedbackBanner({
    required this.message,
    required this.text,
    super.key,
  });

  final ScanMessage message;
  final String text;

  @override
  Widget build(BuildContext context) {
    final success = message == ScanMessage.succeeded;
    final cancelled = message == ScanMessage.cancelled;
    final foreground = success
        ? const Color(0xFF10663F)
        : cancelled
        ? AppColors.textSecondary
        : const Color(0xFF991B1B);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: success
              ? const Color(0xFFDCF5E6)
              : cancelled
              ? const Color(0xFFEDF2FA)
              : const Color(0xFFFFE8E7),
          border: Border.all(color: foreground.withValues(alpha: 0.4)),
          borderRadius: AppTheme.radius,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              success
                  ? Icons.check_circle
                  : cancelled
                  ? Icons.info_outline
                  : Icons.error_outline,
              color: foreground,
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
