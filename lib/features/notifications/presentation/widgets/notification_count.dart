import 'package:material_ui/material_ui.dart';
import '../../../../app/app_theme.dart';
import '../../../../l10n/generated/app_localizations.dart';

class NotificationCount extends StatelessWidget {
  const NotificationCount({required this.count, super.key});
  final int count;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: AppLocalizations.of(context).notificationsCount(count),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Badge(
        backgroundColor: const Color(0xFFDC2626),
        textColor: AppColors.paper,
        label: ExcludeSemantics(child: Text(count > 99 ? '99+' : '$count')),
        child: const Icon(Icons.notifications_outlined, color: AppColors.paper),
      ),
    ),
  );
}
