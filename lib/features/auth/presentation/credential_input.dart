import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../domain/credential_policy.dart';

/// Caps PIN entry to its digit limit and preserves password input exactly.
class CredentialInput extends StatelessWidget {
  const CredentialInput({
    required this.label,
    required this.hint,
    required this.rules,
    required this.controller,
    required this.requiredMessage,
    required this.onChanged,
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
  final CredentialRules rules;
  final TextEditingController controller;
  final String requiredMessage;
  final VoidCallback onChanged;
  final bool enabled;
  final String? serverError;
  final Iterable<String>? autofillHints;
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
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
            obscureText: true,
            keyboardType: rules.digitsOnly
                ? const TextInputType.numberWithOptions()
                : TextInputType.visiblePassword,
            inputFormatters: rules.digitsOnly
                ? [FilteringTextInputFormatter.digitsOnly]
                : null,
            maxLength: rules.digitsOnly ? rules.maxLength : null,
            maxLengthEnforcement: rules.digitsOnly
                ? MaxLengthEnforcement.enforced
                : MaxLengthEnforcement.none,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            autofillHints: autofillHints,
            textInputAction: textInputAction,
            onChanged: (_) => onChanged(),
            onFieldSubmitted: (_) {
              if (enabled) onSubmitted?.call();
            },
            validator: (value) {
              if (value == null || value.trim().isEmpty) return requiredMessage;
              if (rules.accepts(value)) return null;
              return rules.digitsOnly
                  ? labels.pinLengthInvalid
                  : labels.credentialLengthInvalid(
                      rules.minLength,
                      rules.maxLength,
                    );
            },
            decoration: InputDecoration(
              counterText: '',
              hintText: hint,
              errorText: serverError,
              prefixIcon: const Icon(Icons.lock_outline),
            ),
          ),
        ),
      ],
    );
  }
}
