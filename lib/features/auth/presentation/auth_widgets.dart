import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/auth_models.dart';
import '../domain/credential_policy.dart';
import 'credential_input.dart';

extension LocalizedApiFailure on ApiFailure {
  String localize(AppLocalizations strings, {bool changingPassword = false}) =>
      accountDeactivated
      ? strings.authAccountDeactivatedError
      : code == 'ACCESS_CHANGED'
      ? strings.authAccessChangedError
      : message ??
            switch (kind) {
              ApiFailureKind.credentials =>
                changingPassword
                    ? strings.passwordCredentialsError
                    : strings.authCredentialsError,
              ApiFailureKind.validation => strings.authValidationError,
              ApiFailureKind.access => strings.authAccessError,
              ApiFailureKind.network =>
                changingPassword
                    ? strings.passwordNetworkError
                    : strings.authNetworkError,
              ApiFailureKind.invalidResponse =>
                strings.authInvalidResponseError,
              ApiFailureKind.unchanged => strings.authUnchangedError,
              ApiFailureKind.sessionExpired => strings.authSessionExpiredError,
              ApiFailureKind.storage => strings.authStorageError,
              ApiFailureKind.configuration => strings.authConfigurationError,
              ApiFailureKind.request => strings.authRequestError,
            };
}

class ApiFailureView extends StatelessWidget {
  const ApiFailureView({
    required this.failure,
    this.changingPassword = false,
    super.key,
  });

  final ApiFailure failure;
  final bool changingPassword;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final error = Theme.of(context).colorScheme.error;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: error.withValues(alpha: 0.06),
          borderRadius: AppTheme.radius,
          border: Border.all(color: error.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              failure.localize(strings, changingPassword: changingPassword),
              style: TextStyle(color: error),
            ),
            if (failure.fieldErrors['clientType'] case final channelError?)
              Text(
                strings.applicationChannelError(channelError),
                style: TextStyle(color: error),
              ),
          ],
        ),
      ),
    );
  }
}

class AuthShell extends StatelessWidget {
  const AuthShell({
    required this.title,
    this.description,
    required this.icon,
    required this.child,
    this.canPop = false,
    super.key,
  });

  final String title;
  final String? description;
  final IconData icon;
  final Widget child;
  final bool canPop;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: canPop,
    child: Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset(
                    'assets/branding/logo.png',
                    height: 100,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppLocalizations.of(context).welcome,
                    textAlign: TextAlign.center,
                    style: Theme.of(
                      context,
                    ).textTheme.headlineSmall?.copyWith(color: AppColors.paper),
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Icon(icon, size: 36, color: AppColors.primary),
                          const SizedBox(height: 16),
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ),
                          if (description case final text?) ...[
                            const SizedBox(height: 8),
                            Text(
                              text,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                          const SizedBox(height: 24),
                          child,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class AuthField extends StatelessWidget {
  const AuthField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.requiredMessage,
    required this.onChanged,
    this.credentialRules,
    this.enabled = true,
    this.serverError,
    this.autofillHints,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.focusNode,
    super.key,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final String requiredMessage;
  final VoidCallback onChanged;
  final CredentialRules? credentialRules;
  final bool enabled;
  final String? serverError;
  final Iterable<String>? autofillHints;
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    if (credentialRules case final rules?) {
      return CredentialInput(
        rules: rules,
        label: label,
        hint: hint,
        controller: controller,
        requiredMessage: requiredMessage,
        onChanged: onChanged,
        enabled: enabled,
        serverError: serverError,
        autofillHints: autofillHints,
        textInputAction: textInputAction,
        onSubmitted: onSubmitted,
        focusNode: focusNode,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Text(label, style: Theme.of(context).textTheme.titleSmall),
        ),
        const SizedBox(height: 10),
        Semantics(
          label: label,
          child: TextFormField(
            controller: controller,
            focusNode: focusNode,
            enabled: enabled,
            autocorrect: false,
            enableSuggestions: false,
            autofillHints: autofillHints,
            textInputAction: textInputAction,
            onFieldSubmitted: (_) {
              if (enabled) onSubmitted?.call();
            },
            validator: (value) =>
                value == null || value.trim().isEmpty ? requiredMessage : null,
            onChanged: (_) => onChanged(),
            decoration: InputDecoration(
              hintText: hint,
              errorText: serverError,
              prefixIcon: const Icon(Icons.person_outline),
            ),
          ),
        ),
      ],
    );
  }
}

class CredentialPolicyStatus extends StatelessWidget {
  const CredentialPolicyStatus({
    required this.busy,
    required this.failure,
    required this.onRetry,
    super.key,
  });

  final bool busy;
  final ApiFailure? failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (busy) ...[
        const Center(child: CircularProgressIndicator()),
        const SizedBox(height: 16),
        Text(AppLocalizations.of(context).loadingCredentialPolicy),
      ] else ...[
        if (failure case final error?) ApiFailureView(failure: error),
        const SizedBox(height: 16),
        FilledButton(
          style: AppTheme.navyButtonStyle,
          onPressed: onRetry,
          child: Text(AppLocalizations.of(context).retry),
        ),
      ],
    ],
  );
}
