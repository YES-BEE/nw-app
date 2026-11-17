/// HTTP resource transport. Authentication endpoints have their own AuthApi.
abstract interface class ResourceApi {
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  });
}

/// Session ownership stays in auth; resource networking stays in this client.
abstract interface class RequestAuthorizer {
  Future<T> authorize<T>(Future<T> Function(String token) operation);
}

class AuthenticatedApiClient {
  const AuthenticatedApiClient({
    required this.transport,
    required this.session,
  });
  final ResourceApi transport;
  final RequestAuthorizer session;

  Future<Map<String, Object?>> get(String path) => request(path);

  Future<Map<String, Object?>> request(
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) => session.authorize(
    (token) => transport.request(token, path, method: method, body: body),
  );
}
