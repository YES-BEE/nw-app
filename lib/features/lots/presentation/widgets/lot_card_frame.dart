import 'package:material_ui/material_ui.dart';
import '../../../../app/app_theme.dart';

/// The same card surface, header, typography and spacing for both lot workflows.
class LotCardFrame extends StatelessWidget {
  const LotCardFrame({
    required this.number,
    required this.children,
    this.badge,
    super.key,
  });
  final String number;
  final Widget? badge;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    color: AppColors.paper,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: AppTheme.listItemGap),
    shape: const RoundedRectangleBorder(borderRadius: AppTheme.radius),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.inventory_2_outlined,
                color: AppColors.primaryDark,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  number,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (badge != null) ...[const SizedBox(width: 8), badge!],
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );
}
