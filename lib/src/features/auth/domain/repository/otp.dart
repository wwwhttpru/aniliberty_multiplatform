/// One user-initiated device sign-in or approval. No codes are persisted.
abstract interface class IOtpRepository {
  Future<OtpChallenge> requestCode();

  /// Checks only the code issued to this client and saves a successful login.
  Future<void> checkLogin();

  /// Requires an authenticated session and explicit confirmation in the UI.
  Future<void> linkDevice(String code);

  void cancel();
}

/// Deliberately keep the default toString so logs cannot reveal the code.
final class OtpChallenge {
  final String code;
  final DateTime expiresAt;

  const OtpChallenge({required this.code, required this.expiresAt});

  /// Approval and login require an integer. Avoid rounding on the web.
  static int? parseCode(String code) {
    if (!RegExp(r'^[0-9]+$').hasMatch(code)) return null;
    final number = int.tryParse(code);
    if (number == null || number > 0x1FFFFFFFFFFFFF) return null;
    return number;
  }

  int get secondsLeft {
    final ms = expiresAt.difference(DateTime.now()).inMilliseconds;
    return ms <= 0 ? 0 : (ms + 999) ~/ 1000;
  }
}

enum OtpFailure implements Exception {
  waiting,
  alreadyLinked,
  expired,
  invalid,
  rateLimited,
  sessionChanged,
  unavailable,
}
