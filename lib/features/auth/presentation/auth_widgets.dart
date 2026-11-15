import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/auth_models.dart';

extension LocalizedAuthFailure on AuthFailure {
  String localize(AppLocalizations strings, {bool changingPassword = false}) =>
      message ??
      switch (kind) {
        AuthFailureKind.credentials =>
          changingPassword
              ? strings.passwordCredentialsError
              : strings.authCredentialsError,
        AuthFailureKind.validation => strings.authValidationError,
        AuthFailureKind.access => strings.authAccessError,
        AuthFailureKind.network =>
          changingPassword
              ? strings.passwordNetworkError
              : strings.authNetworkError,
        AuthFailureKind.invalidResponse => strings.authInvalidResponseError,
        AuthFailureKind.unchanged => strings.authUnchangedError,
        AuthFailureKind.sessionExpired => strings.authSessionExpiredError,
        AuthFailureKind.storage => strings.authStorageError,
        AuthFailureKind.configuration => strings.authConfigurationError,
        AuthFailureKind.request => strings.authRequestError,
      };
}

class AuthFailureView extends StatelessWidget {
  const AuthFailureView({
    required this.failure,
    this.changingPassword = false,
    super.key,
  });

  final AuthFailure failure;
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
                    style: const TextStyle(
                      color: AppColors.paper,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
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

class AuthField extends StatefulWidget {
  const AuthField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.requiredMessage,
    required this.onChanged,
    this.password = false,
    this.enabled = true,
    this.serverError,
    this.autofillHints,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    super.key,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final String requiredMessage;
  final VoidCallback onChanged;
  final bool password;
  final bool enabled;
  final String? serverError;
  final Iterable<String>? autofillHints;
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Text(
            widget.label,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        const SizedBox(height: 10),
        Semantics(
          label: widget.label,
          child: TextFormField(
            controller: widget.controller,
            enabled: widget.enabled,
            obscureText: widget.password && !_visible,
            autocorrect: false,
            enableSuggestions: false,
            autofillHints: widget.autofillHints,
            textInputAction: widget.textInputAction,
            onFieldSubmitted: (_) {
              if (widget.enabled) widget.onSubmitted?.call();
            },
            validator: (value) => value == null || value.trim().isEmpty
                ? widget.requiredMessage
                : null,
            onChanged: (_) => widget.onChanged(),
            decoration: InputDecoration(
              hintText: widget.hint,
              errorText: widget.serverError,
              prefixIcon: Icon(
                widget.password ? Icons.lock_outline : Icons.person_outline,
              ),
              suffixIcon: widget.password
                  ? IconButton(
                      tooltip: _visible
                          ? strings.hidePassword
                          : strings.showPassword,
                      onPressed: widget.enabled
                          ? () => setState(() => _visible = !_visible)
                          : null,
                      icon: Icon(
                        _visible
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ],
    );
  }
}
