import 'package:material_ui/material_ui.dart';
import '../app_theme.dart';

/// Consistent feedback matching the Process Manager dispatch confirmation.
void showAppFeedback(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.clearSnackBars();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.fixed,
      backgroundColor: isError
          ? Theme.of(context).colorScheme.error
          : AppColors.dispatchBackground,
      content: Text(
        message,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(color: AppColors.paper),
      ),
    ),
  );
}
