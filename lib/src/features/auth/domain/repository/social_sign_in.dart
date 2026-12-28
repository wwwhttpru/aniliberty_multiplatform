/// Providers supported by the login page and the public API.
enum SocialProvider {
  vk('ВКонтакте'),
  patreon('Patreon'),
  google('Google'),
  discord('Discord');

  final String label;
  const SocialProvider(this.label);
}

/// A browser handoff owned by one unauthenticated session.
abstract interface class SocialSignIn {
  Uri get url;

  /// Returns false while the provider has not completed authorization.
  Future<bool> complete();
}

abstract interface class SocialSignInFactory {
  Future<SocialSignIn> start(SocialProvider provider);
}
