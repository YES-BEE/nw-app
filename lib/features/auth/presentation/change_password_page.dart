import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../../../app/widgets/loading_button_label.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../domain/auth_models.dart';
import 'auth_controller.dart';
import 'auth_widgets.dart';

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({required this.controller, super.key});

  final AuthController controller;

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _form = GlobalKey<FormState>();
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _newPinFocus = FocusNode();

  Future<void> _submit() async {
    final auth = widget.controller;
    if (auth.busy) return;
    if (auth.stage == AuthStage.finishingPasswordChange) {
      await auth.finishPasswordChange();
    } else if (_form.currentState!.validate()) {
      FocusScope.of(context).unfocus();
      await auth.changePassword(_currentPassword.text, _newPassword.text);
    }
  }

  @override
  void dispose() {
    _currentPassword.dispose();
    _newPassword.dispose();
    _newPinFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final auth = widget.controller;
    final finishing = auth.stage == AuthStage.finishingPasswordChange;
    final policy = auth.credentialPolicy;
    final title = policy?.isPin == true
        ? strings.changePassword
        : strings.changeTextPassword;
    if (!finishing && policy == null) {
      return AuthShell(
        title: title,
        icon: Icons.lock_reset,
        child: CredentialPolicyStatus(
          busy: auth.busy,
          failure: auth.failure,
          onRetry: auth.reloadCredentialPolicy,
        ),
      );
    }
    final currentError =
        auth.failure?.fieldErrors['currentPassword'] ??
        (auth.failure?.kind == ApiFailureKind.credentials
            ? auth.failure!.localize(strings, changingPassword: true)
            : null);
    return AuthShell(
      title: title,
      icon: Icons.lock_reset,
      description: finishing
          ? strings.passwordFinishingDescription
          : strings.passwordChangeRequiredDescription,
      child: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!finishing) ...[
                AuthField(
                  label: policy!.isPin
                      ? strings.currentPassword
                      : strings.currentTextPassword,
                  onSubmitted: _newPinFocus.requestFocus,
                  hint: policy.isPin
                      ? strings.currentPasswordHint
                      : strings.textPasswordHint,
                  controller: _currentPassword,
                  requiredMessage: policy.isPin
                      ? strings.currentPasswordRequired
                      : strings.currentTextPasswordRequired,
                  credentialRules: policy.existingCredential,
                  enabled: !auth.busy,
                  serverError: currentError,
                  autofillHints: const [AutofillHints.password],
                  onChanged: auth.clearFailure,
                ),
                const SizedBox(height: 20),
                AuthField(
                  label: policy.isPin
                      ? strings.newPassword
                      : strings.newTextPassword,
                  focusNode: _newPinFocus,
                  hint: policy.isPin
                      ? strings.newPasswordHint
                      : strings.textPasswordHint,
                  controller: _newPassword,
                  requiredMessage: policy.isPin
                      ? strings.newPasswordRequired
                      : strings.newTextPasswordRequired,
                  credentialRules: policy.newCredential,
                  enabled: !auth.busy,
                  serverError: auth.failure?.fieldErrors['newPassword'],
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction: TextInputAction.done,
                  onChanged: auth.clearFailure,
                  onSubmitted: _submit,
                ),
                const SizedBox(height: 24),
              ],
              if (auth.failure case final failure?) ...[
                ApiFailureView(failure: failure, changingPassword: true),
                const SizedBox(height: 20),
              ],
              FilledButton(
                onPressed: auth.busy ? null : _submit,
                child: LoadingButtonLabel(
                  loading: auth.busy,
                  label: auth.busy
                      ? strings.pleaseWait
                      : finishing
                      ? strings.finishSessionSetup
                      : title,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                style: AppTheme.navyButtonStyle,
                onPressed: auth.busy ? null : auth.logout,
                child: Text(strings.backToSignIn),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
