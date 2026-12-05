import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_localizations.dart';

/// A full-width secure four-digit credential field.
class PinInput extends StatelessWidget {
  const PinInput({
    required this.label,
    required this.controller,
    required this.requiredMessage,
    required this.onChanged,
    this.hint,
    this.enabled = true,
    this.serverError,
    this.autofillHints,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.focusNode,
    super.key,
  });

  final String label;
  final String? hint;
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
            keyboardType: const TextInputType.numberWithOptions(),
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 4,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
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
              if (value == null || value.isEmpty) {
                return requiredMessage;
              }
              return RegExp(r'^[0-9]{4}$').hasMatch(value)
                  ? null
                  : labels.pinLengthInvalid;
            },
            decoration: InputDecoration(
              hintText: hint ?? labels.passwordHint,
              prefixIcon: const Icon(Icons.lock_outline),
              counterText: '',
              errorText: serverError,
              errorMaxLines: 3,
            ),
          ),
        ),
      ],
    );
  }
}
