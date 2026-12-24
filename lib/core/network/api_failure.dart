enum ApiFailureKind {
  credentials,
  validation,
  access,
  network,
  invalidResponse,
  unchanged,
  sessionExpired,
  storage,
  configuration,
  request,
}

class ApiFailure implements Exception {
  const ApiFailure(
    this.kind, {
    this.status,
    this.code,
    this.message,
    this.fieldErrors = const {},
  });

  bool get accountDeactivated => code == 'ACCOUNT_DEACTIVATED';
  bool get accessChanged => code == 'ACCESS_CHANGED';
  bool get sessionRevoked => accountDeactivated || accessChanged;

  final ApiFailureKind kind;
  final int? status;
  final String? code;
  final String? message;
  final Map<String, String> fieldErrors;
}
