abstract interface class IEmailVerification {
  Future<void> verify(String code);
  void cancel();
}

enum VerificationFailure implements Exception {
  invalidCode,
  rateLimited,
  restricted,
  unavailable,
  sessionChanged,
}
