import 'package:material_ui/material_ui.dart';
import '../../../../app/app_theme.dart';

class ScannerTarget extends StatelessWidget {
  const ScannerTarget({required this.busy, required this.ready, super.key});

  final bool busy;
  final bool ready;

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox.square(
      dimension: 176,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFE0EAFE)),
              color: const Color(0xFFF6F9FF),
            ),
          ),
          if (busy)
            const Positioned.fill(
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
          Container(
            width: 132,
            height: 132,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFEAF1FF),
              border: Border.all(color: const Color(0xFFD6E4FF)),
            ),
            child: Icon(
              Icons.nfc,
              size: 68,
              color: ready ? AppColors.primary : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    ),
  );
}
