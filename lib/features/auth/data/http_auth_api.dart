import '../../../core/network/authenticated_api_client.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../domain/auth_api.dart';
import '../domain/auth_models.dart';
import '../domain/credential_policy.dart';

class HttpAuthApi implements AuthApi, ResourceApi {
  HttpAuthApi({
    required this.baseUrl,
    this.version = 'v1',
    http.Client? client,
    this.allowInsecure = false,
  }) : _client = client ?? http.Client();

  // Debug launches use the checked-in development config. Explicit build
  // defines take precedence; profile/release builds require their own config.
  static Future<HttpAuthApi> fromConfiguration({http.Client? client}) async {
    final defaults = kDebugMode
        ? Map<String, Object?>.from(
            jsonDecode(await rootBundle.loadString('config/development.json'))
                as Map<String, dynamic>,
          )
        : const <String, Object?>{};
    return HttpAuthApi.fromEnvironment(defaults: defaults, client: client);
  }

  factory HttpAuthApi.fromEnvironment({
    Map<String, Object?> defaults = const {},
    http.Client? client,
  }) => HttpAuthApi(
    baseUrl: const bool.hasEnvironment('API_BASE_URL')
        ? const String.fromEnvironment('API_BASE_URL')
        : defaults['API_BASE_URL'] as String? ?? '',
    version: const bool.hasEnvironment('API_VERSION')
        ? const String.fromEnvironment('API_VERSION')
        : defaults['API_VERSION'] as String? ?? 'v1',
    allowInsecure: const bool.hasEnvironment('ALLOW_INSECURE_API')
        ? const bool.fromEnvironment('ALLOW_INSECURE_API')
        : defaults['ALLOW_INSECURE_API'] == true,
    client: client,
  );

  final String baseUrl;
  final String version;
  final bool allowInsecure;
  final http.Client _client;

  Uri _endpoint(String path, {bool resource = false}) {
    final base = Uri.tryParse(baseUrl.trim());
    if (base == null ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        base.hasQuery ||
        base.hasFragment ||
        (base.scheme != 'https' && !(base.scheme == 'http' && allowInsecure)) ||
        !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(version)) {
      throw const ApiFailure(ApiFailureKind.configuration);
    }
    return base.replace(
      path:
          '${base.path.replaceAll(RegExp(r'/+$'), '')}/api/$version/${resource ? '' : 'auth/'}$path',
    );
  }

  Future<Map<String, Object?>> _request(
    String path, {
    String method = 'POST',
    String? token,
    Map<String, Object?>? body,
    bool emptyResponse = false,
    bool resource = false,
  }) async {
    final uri = _endpoint(
      path.split('?').first,
      resource: resource,
    ).replace(query: path.contains('?') ? path.split('?').last : null);
    final abort = Completer<void>();
    final timeout = Timer(const Duration(seconds: 10), () => abort.complete());
    try {
      final request =
          http.AbortableRequest(method, uri, abortTrigger: abort.future)
            ..followRedirects = false
            ..headers.addAll({
              'Accept': 'application/json, application/problem+json',
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            });
      if (body != null) request.body = jsonEncode(body);
      final response = await http.Response.fromStream(
        await _client.send(request),
      );
      Object? decoded;
      try {
        decoded = jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        decoded = response.body;
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _failure(decoded, response.statusCode);
      }
      if (emptyResponse) return const {};
      if (decoded is! Map<String, dynamic>) {
        throw const ApiFailure(ApiFailureKind.invalidResponse);
      }
      return Map<String, Object?>.from(decoded);
    } on ApiFailure {
      rethrow;
    } on Exception {
      throw const ApiFailure(ApiFailureKind.network);
    } finally {
      timeout.cancel();
    }
  }

  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) =>
      _request(path, method: method, token: token, body: body, resource: true);

  static String? _safeText(Object? value) {
    if (value is! String) return null;
    final text = value.trim();
    if (text.isEmpty ||
        text.length > 1000 ||
        RegExp(r'<\/?[a-z!][^>]*>', caseSensitive: false).hasMatch(text) ||
        RegExp(r'\n\s*at\s|Traceback|java\.[\w.]+Exception').hasMatch(text)) {
      return null;
    }
    return text;
  }

  static ApiFailure _failure(Object? decoded, int status) {
    if (decoded is! Map<String, dynamic> ||
        decoded['detail'] is! String ||
        (decoded['code'] != null && decoded['code'] is! String)) {
      return ApiFailure(ApiFailureKind.invalidResponse, status: status);
    }
    final problem = decoded;
    final fields = problem['fieldErrors'];
    final errors = <String, String>{};
    if (fields != null) {
      if (fields is! Map<String, dynamic>) {
        return ApiFailure(ApiFailureKind.invalidResponse, status: status);
      }
      for (final field in fields.entries) {
        if (field.value is! String) {
          return ApiFailure(ApiFailureKind.invalidResponse, status: status);
        }
        final text = _safeText(field.value);
        if (text != null) errors[field.key] = text;
      }
    }
    return ApiFailure(
      status == 401
          ? ApiFailureKind.credentials
          : status == 403
          ? ApiFailureKind.access
          : errors.isNotEmpty
          ? ApiFailureKind.validation
          : ApiFailureKind.request,
      status: status,
      code: _safeText(problem['code']),
      message: _safeText(problem['detail']),
      fieldErrors: errors,
    );
  }

  @override
  Future<AccessToken> login(String username, String password) async =>
      AccessToken.fromResponse(
        await _request(
          'login',
          body: {
            'username': username.trim(),
            'password': password,
            'clientType': 'PAD',
          },
        ),
      );

  @override
  Future<AuthProfile> profile(String accessToken) async =>
      AuthProfile.fromResponse(
        await _request('me', method: 'GET', token: accessToken),
      );

  @override
  Future<RefreshToken> issueRefreshToken(String accessToken) async =>
      RefreshToken.fromResponse(
        await _request('refresh-tokens', token: accessToken),
      );

  @override
  Future<AccessToken> refresh(String refreshToken) async =>
      AccessToken.fromResponse(
        await _request('refresh', body: {'refreshToken': refreshToken}),
      );

  @override
  Future<AccessToken> changePassword(
    String accessToken,
    String currentPassword,
    String newPassword,
  ) async {
    final response = await _request(
      'change-password',
      token: accessToken,
      body: {'currentPassword': currentPassword, 'newPassword': newPassword},
    );
    if (response['changed'] is! bool) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    if (response['changed'] != true) {
      throw const ApiFailure(ApiFailureKind.unchanged);
    }
    final authentication = response['authentication'];
    if (authentication is! Map<String, Object?>) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return AccessToken.fromResponse(authentication);
  }

  @override
  Future<CredentialPolicy> credentialPolicy() async =>
      CredentialPolicy.fromJson(
        await _request('credential-policy', method: 'GET'),
      );

  @override
  Future<void> logout(String accessToken, String refreshToken) async {
    await _request(
      'logout',
      token: accessToken,
      body: {'refreshToken': refreshToken},
      emptyResponse: true,
    );
  }

  @override
  void close() => _client.close();
}
