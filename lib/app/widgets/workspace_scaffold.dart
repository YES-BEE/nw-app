import '../../l10n/generated/app_localizations.dart';

import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';

class WorkspaceScaffold extends StatelessWidget {
  const WorkspaceScaffold({
    required this.body,
    required this.onLogout,
    this.onBack,
    this.headerActions = const [],
    super.key,
  });
  final Widget body;
  final VoidCallback onLogout;
  final VoidCallback? onBack;
  final List<Widget> headerActions;

  @override
  Widget build(BuildContext context) => Theme(
    data: AppTheme.standard,
    child: Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: onBack == null
            ? null
            : IconButton(
                tooltip: backLabel ?? AppLocalizations.of(context).backToStyles,
                icon: const Icon(Icons.arrow_back),
                onPressed: onBack,
              ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/branding/logo.png',
              height: 40,
              fit: BoxFit.contain,
              semanticLabel: 'No Wash',
            ),
            const SizedBox(width: 10),
            const Flexible(
              child: Text(
                'NW Pad',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          ...headerActions,
          IconButton(
            tooltip: AppLocalizations.of(context).logOutAction,
            icon: const Icon(Icons.logout),
            onPressed: onLogout,
          ),
        ],
      ),
      body: SafeArea(top: false, child: body),
    ),
  );
}
