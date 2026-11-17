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

  final ApiFailureKind kind;
  final int? status;
  final String? code;
  final String? message;
  final Map<String, String> fieldErrors;
}
