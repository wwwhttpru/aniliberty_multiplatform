import 'dart:typed_data';

import 'package:aniliberty_multiplatform/src/features/auth/data/datasource/auth_local_db.dart';
import 'package:aniliberty_multiplatform/src/features/auth/data/interceptor/auth_interceptor.dart';
import 'package:aniliberty_multiplatform/src/features/profile/domain/account_repository.dart';
import 'package:dio/dio.dart';

/// Settings used by www.aniliberty.top. The public OpenAPI only describes
/// profile reads. See the site's account, sessions and site settings modules:
/// https://cdn.anilibria.top/static/CAEDJMaE.js
/// https://cdn.anilibria.top/static/BrXrh5Ee.js
/// https://cdn.anilibria.top/static/V8uEeocn.js
final class AccountRepository implements IAccountRepository {
  static const _settings = '/accounts/users/me/settings';
  static const _sessions = '$_settings/sessions';
  static const _account = '$_settings/account';

  final Dio _client;
  final IAuthLocalDB _auth;
  final Object _session;

  AccountRepository({required this._client, required IAuthLocalDB auth})
    : _auth = auth,
      _session = auth.session;

  bool get _active =>
      identical(_session, _auth.session) && _auth.currentToken != null;

  Future<Object?> _request(
    String path, {
    required String method,
    Object? body,
  }) async {
    if (!_active) throw const AccountException('Войдите в аккаунт ещё раз');
    try {
      final result = await _client.request<Object?>(
        path,
        data: body,
        options: Options(
          method: method,
          extra: {AuthInterceptor.sessionKey: _session},
          contentType: body is FormData
              ? Headers.multipartFormDataContentType
              : null,
        ),
      );
      if (!_active) throw const AccountException('Аккаунт изменился');
      return result.data;
    } on DioException catch (error, stack) {
      Error.throwWithStackTrace(_failure(error), stack);
    }
  }

  @override
  Future<List<AccountSession>> sessions() async {
    final data = await _request('$_sessions/fetchUserSessions', method: 'GET');
    if (data is! List<Object?>) {
      throw const AccountException('Не удалось прочитать список сеансов');
    }
    final devices = data.map(_device).toList()..sort(_byActivity);
    return List.unmodifiable(devices);
  }

  @override
  Future<void> revoke(AccountSession session) async {
    final id = session.id;
    if (session.current || id.isEmpty || id == '.' || id == '..') {
      throw const AccountException('Нельзя завершить этот сеанс');
    }
    await _request(
      '$_sessions/deleteUserSession/${Uri.encodeComponent(id)}',
      method: 'DELETE',
    );
  }

  @override
  Future<void> revokeOthers() async {
    await _request('$_sessions/deleteAllOtherSessions', method: 'DELETE');
  }

  @override
  Future<void> toggleAd(AccountAd preference) async {
    final action = switch (preference) {
      AccountAd.video => 'toggleIsWithVideoAds',
      AccountAd.everyEpisode => 'toggleIsWithVideoAdsAlways',
      AccountAd.content => 'toggleIsWithContentAds',
    };
    await _request('$_settings/site/$action', method: 'POST');
  }

  @override
  Future<void> changeNickname(String nickname) =>
      _update('updateNickname', {'new_nickname': nickname.trim()});

  @override
  Future<void> changeLogin(String login) =>
      _update('updateLogin', {'new_login': login.trim()});

  @override
  Future<void> changeAvatar(Uint8List? png) {
    final body = png == null
        ? null
        : FormData.fromMap({
            'avatar': MultipartFile.fromBytes(
              png,
              filename: 'avatar.png',
              contentType: DioMediaType('image', 'png'),
            ),
          });
    return _update('updateAvatar', body);
  }

  @override
  Future<void> requestEmailCode(String email) => _update(
    'sendVerificationTokenToUpdateEmail',
    {'new_email': email.trim()},
  );

  @override
  Future<void> confirmEmail(String code) => _update(
    'verifySentTokenToUpdateEmail',
    {'verification_token': code.trim()},
  );

  @override
  Future<void> changePassword({
    required String current,
    required String password,
    required String confirmation,
  }) async {
    if (password != confirmation) {
      throw const AccountException('Пароли не совпадают');
    }
    await _update('updatePassword', {
      'current_password': current,
      'new_password': password,
      'new_password_confirmation': confirmation,
    });
  }

  Future<void> _update(String action, Object? body) async {
    await _request('$_account/$action', method: 'POST', body: body);
  }

  @override
  Future<AccountDeletion> deleteAccount() async {
    await _request('$_account/deleteAccount', method: 'DELETE');
    // Logout is a separate operation. A failure here must not prompt the
    // user to repeat an already accepted deletion or clear a newer login.
    var signedOut = true;
    try {
      await _request('/accounts/users/auth/logout', method: 'POST');
    } on AccountException {
      signedOut = false;
    }
    if (_active) {
      try {
        await _auth.deleteToken(session: _session);
      } on Exception {
        if (_active) return AccountDeletion.signOutFailed;
      }
    }
    return signedOut
        ? AccountDeletion.signedOut
        : AccountDeletion.signedOutLocally;
  }
}

int _byActivity(AccountSession a, AccountSession b) {
  if (a.current != b.current) return a.current ? -1 : 1;
  final first = a.lastActive;
  final second = b.lastActive;
  if (first == null) return second == null ? 0 : 1;
  return second == null ? -1 : second.compareTo(first);
}

String? _text(Object? value) {
  if (value is String && value.trim().isNotEmpty) return value;
  if (value is num) return value.toString();
  return null;
}

String? _label(Object? value) {
  if (value is! Map<String, Object?>) return null;
  final label = [
    _text(value['name']),
    _text(value['version']),
    _text(value['platform']),
  ].nonNulls.join(' ');
  return label.isEmpty ? null : label;
}

AccountSession _device(Object? data) {
  if (data
      case final Map<String, Object?> row &&
          {'id': final Object rawId, 'is_current': final bool current}) {
    final id = _text(rawId);
    if (id == null) throw const AccountException('Неизвестный сеанс');
    final active = _text(row['last_active']);
    return AccountSession(
      id: id,
      current: current,
      mobile: row['is_mobile'] == true,
      device: _label(row['device']),
      browser: _label(row['browser']),
      country: switch (row['location']) {
        {'country': final String country} => country,
        _ => null,
      },
      address: _text(row['ip_address']),
      userAgent: _text(row['user_agent']),
      lastActive: active == null ? null : DateTime.tryParse(active),
    );
  }
  throw const AccountException('Не удалось прочитать данные устройства');
}

AccountException _failure(DioException error) {
  final status = error.response?.statusCode;
  final message = switch (status) {
    401 => 'Войдите в аккаунт ещё раз',
    403 => 'Сервер ограничил доступ к этой настройке. Попробуйте на сайте AniLiberty.',
    404 => 'Настройка или сеанс больше недоступны',
    413 => 'Изображение слишком большое',
    422 => _validationError(error.response?.data),
    429 => 'Слишком много запросов. Повторите позже.',
    _ => 'Не удалось получить ответ от сервера. Проверьте соединение.',
  };
  return AccountException(message, restricted: status == 403, cause: error);
}

String _validationError(Object? data) {
  if (data case {'errors': final Map<String, Object?> fields}) {
    if (fields.containsKey('new_nickname')) return 'Проверьте никнейм';
    if (fields.containsKey('new_login')) return 'Проверьте логин';
    if (fields.containsKey('new_email')) return 'Проверьте адрес почты';
    if (fields.containsKey('verification_token')) {
      return 'Проверьте код из письма';
    }
    if (fields.containsKey('current_password')) {
      return 'Проверьте текущий пароль';
    }
    if (fields.containsKey('new_password')) return 'Выберите другой пароль';
    if (fields.containsKey('avatar')) return 'Выберите другое изображение';
  }
  return 'Проверьте введённые данные';
}
