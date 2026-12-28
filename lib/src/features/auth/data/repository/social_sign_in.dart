import 'package:aniliberty_multiplatform/src/features/auth/data/datasource/auth_local_db.dart';
import 'package:aniliberty_multiplatform/src/features/auth/data/interceptor/auth_interceptor.dart';
import 'package:aniliberty_multiplatform/src/features/auth/data/model/auth_token.dart';
import 'package:aniliberty_multiplatform/src/features/auth/domain/repository/social_sign_in.dart';
import 'package:dio/dio.dart';

/// Accounts.Users.Auth.Social in https://aniliberty.top/api/docs/v1
final class SocialSignInRepository implements SocialSignInFactory {
  final Dio _client;
  final IAuthLocalDB _auth;
  const SocialSignInRepository({required this._client, required this._auth});

  @override
  Future<SocialSignIn> start(SocialProvider provider) async {
    final session = _auth.session;
    if (_auth.currentToken != null) throw const AuthSessionChanged();
    final response = await _client.get<Object?>(
      '/accounts/users/auth/social/${provider.name}/login',
      options: Options(extra: {AuthInterceptor.sessionKey: session}),
    );
    if (!identical(session, _auth.session)) {
      throw const AuthSessionChanged();
    }
    if (response.data
        case {'url': final String url, 'state': final String state}
        when state.isNotEmpty) {
      final uri = Uri.parse(url);
      if (uri.isScheme('https') &&
          uri.host.isNotEmpty &&
          uri.userInfo.isEmpty) {
        return _Pending(
          url: uri,
          client: _client,
          auth: _auth,
          session: session,
          state: state,
        );
      }
    }
    throw const FormatException('Invalid social login challenge');
  }
}

final class _Pending implements SocialSignIn {
  @override
  final Uri url;
  final Dio _client;
  final IAuthLocalDB _auth;
  final Object _session;
  final String _state;
  const _Pending({
    required this.url,
    required this._client,
    required this._auth,
    required this._session,
    required this._state,
  });

  @override
  Future<bool> complete() async {
    final response = await _client.get<Object?>(
      '/accounts/users/auth/social/authenticate',
      queryParameters: {'state': _state},
      options: Options(
        extra: {AuthInterceptor.sessionKey: _session},
        validateStatus: (status) => status == 200 || status == 404,
      ),
    );
    if (!identical(_session, _auth.session)) throw const AuthSessionChanged();
    if (response.statusCode == 404) return false;
    if (response.data case {'token': final String token}
        when token.isNotEmpty) {
      await _auth.createOrUpdateToken(
        AuthToken(token: token),
        session: _session,
      );
      return true;
    }
    throw const FormatException('Invalid login response');
  }
}
