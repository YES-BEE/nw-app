import '../../l10n/generated/app_localizations.dart';

import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';
import '../workspace_identity.dart';
import '../../features/auth/presentation/auth_controller.dart';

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
  Widget build(BuildContext context) {
    final auth = WorkspaceIdentity.authOf(context);
    if (auth == null) return _buildWorkspace(context, null);
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) => _buildWorkspace(
        context,
        auth.stage == AuthStage.authenticated && auth.username.isNotEmpty
            ? auth.username
            : null,
      ),
    );
  }

  Widget _buildWorkspace(BuildContext context, String? username) {
    final greeting = username == null
        ? null
        : AppLocalizations.of(context).welcomeUser(username);
    return Theme(
      data: AppTheme.standard,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          leading: onBack == null
              ? null
              : IconButton(
                  tooltip: AppLocalizations.of(context).backToStyles,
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
        body: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (greeting != null)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    greeting,
                    softWrap: true,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                      color: AppColors.paper,
                    ),
                  ),
                ),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}
