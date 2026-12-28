import 'dart:typed_data';

/// One device signed in to the account. The current device uses logout
/// instead of the remote session revocation actions.
final class AccountSession {
  final String id;
  final bool current;
  final String? device;
  final String? browser;
  final String? country;
  final String? address;
  final String? userAgent;
  final DateTime? lastActive;
  final bool mobile;

  const AccountSession({
    required this.id,
    required this.current,
    this.device,
    this.browser,
    this.country,
    this.address,
    this.userAgent,
    this.lastActive,
    this.mobile = false,
  });
}

enum AccountAd { video, everyEpisode, content }

/// A deletion request is already accepted in each of these states.
enum AccountDeletion { signedOut, signedOutLocally, signOutFailed }

/// Pinned to the authenticated session that opened the settings screen.
abstract interface class IAccountRepository {
  Future<List<AccountSession>> sessions();
  Future<void> revoke(AccountSession session);
  Future<void> revokeOthers();

  /// The server toggles an existing preference, so never retry blindly.
  Future<void> toggleAd(AccountAd preference);

  Future<void> changeNickname(String nickname);
  Future<void> changeLogin(String login);

  /// A null image removes the current avatar.
  Future<void> changeAvatar(Uint8List? png);

  Future<void> requestEmailCode(String email);
  Future<void> confirmEmail(String code);
  Future<void> changePassword({
    required String current,
    required String password,
    required String confirmation,
  });

  Future<AccountDeletion> deleteAccount();
}

/// Only [message] may be shown to the user. Never render request data.
final class AccountException implements Exception {
  final String message;
  final bool restricted;
  final Object? cause;

  const AccountException(this.message, {this.restricted = false, this.cause});
}
