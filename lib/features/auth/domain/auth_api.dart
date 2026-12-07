import 'auth_models.dart';
import 'credential_policy.dart';

abstract interface class AuthApi {
  Future<CredentialPolicy> credentialPolicy();
  Future<AccessToken> login(String username, String password);
  Future<AuthProfile> profile(String accessToken);
  Future<RefreshToken> issueRefreshToken(String accessToken);
  Future<AccessToken> refresh(String refreshToken);
  Future<AccessToken> changePassword(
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
