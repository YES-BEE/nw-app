import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../app/app_theme.dart';
import '../../../app/widgets/loading_button_label.dart';
import 'auth_controller.dart';
import 'auth_widgets.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({required this.controller, super.key});

  final AuthController controller;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _pinFocus = FocusNode();

  Future<void> _submit() async {
    if (widget.controller.busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    await widget.controller.signIn(_username.text, _password.text);
    if (widget.controller.stage != AuthStage.signedOut) {
      TextInput.finishAutofillContext();
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _pinFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final auth = widget.controller;
    final policy = auth.credentialPolicy;
    if (policy == null) {
      return AuthShell(
        title: strings.signIn,
        icon: Icons.lock_outline,
        canPop: true,
        child: CredentialPolicyStatus(
          busy: auth.busy,
          failure: auth.failure,
          onRetry: auth.reloadCredentialPolicy,
        ),
      );
    }
    return AuthShell(
      title: strings.signIn,
      icon: Icons.lock_outline,
      canPop: true,
      child: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (auth.failure case final failure?) ...[
                ApiFailureView(failure: failure),
                const SizedBox(height: 20),
              ],
              AuthField(
                label: strings.username,
                onSubmitted: _pinFocus.requestFocus,
                hint: strings.usernameHint,
                controller: _username,
                requiredMessage: strings.usernameRequired,
                enabled: !auth.busy,
                serverError: auth.failure?.fieldErrors['username'],
                autofillHints: const [AutofillHints.username],
                onChanged: auth.clearFailure,
              ),
              const SizedBox(height: 20),
              AuthField(
                label: policy.isPin ? strings.password : strings.textPassword,
                focusNode: _pinFocus,
                hint: policy.isPin
                    ? strings.passwordHint
                    : strings.textPasswordHint,
                controller: _password,
                requiredMessage: policy.isPin
                    ? strings.passwordRequired
                    : strings.textPasswordRequired,
                credentialRules: policy.existingCredential,
                enabled: !auth.busy,
                serverError: auth.failure?.fieldErrors['password'],
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                onChanged: auth.clearFailure,
                onSubmitted: _submit,
              ),
              const SizedBox(height: 24),
              FilledButton(
                style: AppTheme.navyButtonStyle,
                onPressed: auth.busy ? null : _submit,
                child: LoadingButtonLabel(
                  loading: auth.busy,
                  spinnerColor: AppColors.styleCardAccent,
                  label: auth.busy
                      ? auth.loggingOut
                            ? strings.pleaseWait
                            : strings.signingIn
                      : strings.signIn,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
