export '../../../core/network/api_failure.dart';
import '../../../core/network/api_failure.dart';

class AccessToken {
  const AccessToken(this.value, this.expiresAt);

  final String value;
  final DateTime expiresAt;

  factory AccessToken.fromResponse(Map<String, Object?> json) {
    final token = json['accessToken'];
    final seconds = json['expiresIn'];
    if (token is! String ||
        token.trim().isEmpty ||
        json['tokenType'] != 'Bearer' ||
        seconds is! num ||
        !seconds.isFinite ||
        seconds <= 0 ||
        seconds > 315360000 ||
        json['username'] is! String ||
        (json['username'] as String).trim().isEmpty) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return AccessToken(
      token,
      DateTime.now().toUtc().add(
        Duration(milliseconds: (seconds * 1000).round()),
      ),
    );
  }
}

class RefreshToken {
  const RefreshToken(this.value, this.expiresAt);

  final String value;
  final DateTime expiresAt;
  bool get isValid => expiresAt.isAfter(DateTime.now().toUtc());

  factory RefreshToken.fromResponse(Map<String, Object?> json) {
    final token = json['refreshToken'];
    final expiresAt = json['expiresAt'];
    final expiry = expiresAt is String ? DateTime.tryParse(expiresAt) : null;
    if (token is! String ||
        token.trim().isEmpty ||
        expiry == null ||
        !expiry.isAfter(DateTime.now().toUtc())) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return RefreshToken(token, expiry.toUtc());
  }
}

class AuthProfile {
  const AuthProfile({
    required this.username,
    required this.displayName,
    required this.mustChangePassword,
    this.role = '',
    this.moduleKeys = const {},
  });

  final String username;
  final String displayName;
  final bool mustChangePassword;
  final String role;
  final Set<String> moduleKeys;

  bool hasModule(String key) => moduleKeys.contains(key);

  factory AuthProfile.fromResponse(Map<String, Object?> json) {
    final username = json['username'];
    final displayName = json['display_name'];
    final requiredChange = json['must_change_password'];
    final initialExpiry = json['initial_password_expires_at'];
    if (username is! String ||
        username.trim().isEmpty ||
        displayName is! String ||
        requiredChange is! bool ||
        json['enabled'] is! bool ||
        (json['status'] != 'ACTIVE' && json['status'] != 'INACTIVE') ||
        (initialExpiry != null &&
            (initialExpiry is! String ||
                DateTime.tryParse(initialExpiry) == null))) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    if (json['enabled'] != true ||
        json['status'] != 'ACTIVE' ||
        json['clientType'] != 'PAD') {
      throw const ApiFailure(ApiFailureKind.access);
    }
    final rawModules = json['modules'];
    final moduleKeys = <String>{};
    if (rawModules != null) {
      if (rawModules is! List) {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      for (final module in rawModules) {
        final key = module is Map ? module['key'] : null;
        if (key is! String || key.trim().isEmpty) {
          throw const ApiFailure(ApiFailureKind.invalidResponse);
        }
        moduleKeys.add(key.trim());
      }
    }
    return AuthProfile(
      role: json['role'] as String? ?? '',
      moduleKeys: Set.unmodifiable(moduleKeys),
      username: username,
      displayName: displayName,
      mustChangePassword: requiredChange || initialExpiry != null,
    );
  }
}

// Only tokens and recovery state are stored. Passwords never enter this model.
class StoredSession {
  const StoredSession({
    required this.access,
    this.refresh,
    this.passwordChangePending = false,
  });

  final AccessToken access;
  final RefreshToken? refresh;
  final bool passwordChangePending;

  Map<String, Object?> toJson() => {
    'accessToken': access.value,
    'accessExpiresAt': access.expiresAt.toIso8601String(),
    if (refresh case final refresh?) ...{
      'refreshToken': refresh.value,
      'refreshExpiresAt': refresh.expiresAt.toIso8601String(),
    },
    'passwordChangePending': passwordChangePending,
  };

  factory StoredSession.fromJson(Map<String, Object?> json) {
    final token = json['accessToken'];
    final expiryValue = json['accessExpiresAt'];
    final expiry = expiryValue is String
        ? DateTime.tryParse(expiryValue)
        : null;
    final pending = json['passwordChangePending'];
    if (token is! String ||
        token.trim().isEmpty ||
        expiry == null ||
        pending is! bool) {
      throw const FormatException('Invalid saved session');
    }
    RefreshToken? refresh;
    if (json['refreshToken'] != null) {
      final refreshValue = json['refreshToken'];
      final refreshExpiry = json['refreshExpiresAt'];
      final parsed = refreshExpiry is String
          ? DateTime.tryParse(refreshExpiry)
          : null;
      if (refreshValue is! String ||
          refreshValue.trim().isEmpty ||
          parsed == null) {
        throw const FormatException('Invalid saved session');
      }
      refresh = RefreshToken(refreshValue, parsed.toUtc());
    }
    return StoredSession(
      access: AccessToken(token, expiry.toUtc()),
      refresh: refresh,
      passwordChangePending: pending,
    );
  }
}
