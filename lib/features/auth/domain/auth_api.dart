import 'auth_models.dart';

abstract interface class AuthApi {
  Future<AccessToken> login(String username, String password);
  Future<AuthProfile> profile(String accessToken);
  Future<RefreshToken> issueRefreshToken(String accessToken);
  Future<AccessToken> refresh(String refreshToken);
  Future<void> changePassword(
    String accessToken,
    String currentPassword,
    String newPassword,
  );
  Future<void> logout(String accessToken, String refreshToken);
  void close();
}

abstract interface class SessionStore {
  Future<StoredSession?> read();
  Future<void> write(StoredSession session);
  Future<void> clear();
}

abstract interface class LotApi {
  Future<Map<String, Object?>> lotRequest(
    String token,
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  });
}
