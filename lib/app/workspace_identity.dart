import 'package:material_ui/material_ui.dart';
import '../features/auth/presentation/auth_controller.dart';

/// Shares the signed-in username with workspace headers, including pushed routes.
class WorkspaceIdentity extends InheritedWidget {
  const WorkspaceIdentity({
    required this.auth,
    required super.child,
    super.key,
  });

  final AuthController auth;

  static AuthController? authOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WorkspaceIdentity>()?.auth;

  @override
  bool updateShouldNotify(WorkspaceIdentity oldWidget) =>
      auth != oldWidget.auth;
}
