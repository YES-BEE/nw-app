import '../../../core/network/api_failure.dart';

class CredentialRules {
  const CredentialRules({
    required this.minLength,
    required this.maxLength,
    required this.digitsOnly,
  });

  final int minLength;
  final int maxLength;
  final bool digitsOnly;

  factory CredentialRules.fromJson(Map<String, Object?> json) {
    final min = json['minLength'];
    final max = json['maxLength'];
    final digits = json['digitsOnly'];
    if (min is! int ||
        max is! int ||
        digits is! bool ||
        min < 1 ||
        max > 1024 ||
        min > max) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return CredentialRules(minLength: min, maxLength: max, digitsOnly: digits);
  }

  bool accepts(String value) {
    final length = value.runes.length;
    return value.trim().isNotEmpty &&
        length >= minLength &&
        length <= maxLength &&
        (!digitsOnly || RegExp(r'^[0-9]+$').hasMatch(value));
  }
}

class CredentialPolicy {
  const CredentialPolicy({
    required this.mode,
    required this.newCredential,
    required this.existingCredential,
    required this.version,
  });

  final String mode;
  final CredentialRules newCredential;
  final CredentialRules existingCredential;
  final String version;
  bool get isPin => mode == 'PIN';

  factory CredentialPolicy.fromJson(Map<String, Object?> json) {
    final mode = json['mode'];
    final version = json['policyVersion'];
    final existing = json['existingCredential'];
    if ((mode != 'PIN' && mode != 'PASSWORD') ||
        version is! String ||
        version.trim().isEmpty ||
        json['lengthUnit'] != 'UNICODE_CODE_POINTS' ||
        json['blankAllowed'] != false ||
        json['preserveWhitespace'] != true ||
        existing is! Map<String, Object?>) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    final rules = CredentialRules.fromJson(json);
    final existingRules = CredentialRules.fromJson(existing);
    if ((mode == 'PIN' &&
            (rules.minLength != 4 ||
                rules.maxLength != 4 ||
                !rules.digitsOnly)) ||
        (mode == 'PASSWORD' && rules.digitsOnly) ||
        existingRules.minLength != rules.minLength ||
        existingRules.maxLength != rules.maxLength ||
        existingRules.digitsOnly != rules.digitsOnly) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return CredentialPolicy(
      mode: mode as String,
      newCredential: rules,
      existingCredential: existingRules,
      version: version,
    );
  }
}
