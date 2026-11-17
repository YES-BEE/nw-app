import 'package:nw_pad/core/network/authenticated_api_client.dart';
import 'package:nw_pad/features/auth/presentation/auth_controller.dart';

/// Operator-only tests must not accidentally request style or lot resources.
class UnusedResources implements ResourceApi {
  @override
  Future<Map<String, Object?>> request(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) => throw StateError('Unexpected resource request: $method $path');
}

AuthenticatedApiClient testResources(AuthController auth) =>
    AuthenticatedApiClient(transport: UnusedResources(), session: auth);
