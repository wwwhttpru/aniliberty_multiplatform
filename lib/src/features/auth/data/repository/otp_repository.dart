import 'package:aniliberty_multiplatform/src/features/auth/data/datasource/auth_local_db.dart';
import 'package:aniliberty_multiplatform/src/features/auth/data/interceptor/auth_interceptor.dart';
import 'package:aniliberty_multiplatform/src/features/auth/data/model/auth_token.dart';
import 'package:aniliberty_multiplatform/src/features/auth/domain/repository/otp.dart';
import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

/// Accounts.Otp in https://aniliberty.top/api/docs/v1
/// A challenge belongs to a single request and a single local session.
final class OtpRepository implements IOtpRepository {
  final Dio _client;
  final IAuthLocalDB _auth;
  final Object _session;
  final _cancel = CancelToken();
  OtpChallenge? _challenge;
  String? _deviceId;

  OtpRepository({required this._client, required IAuthLocalDB auth})
    : _auth = auth,
      _session = auth.session;

  @override
  Future<OtpChallenge> requestCode() async {
    _checkSession(authenticated: false);
    _challenge = null;
    // The server only needs to correlate this code and the login check.
    final id = _deviceId = const Uuid().v4();
    final data = await _post('get', {'device_id': id});
    if (id != _deviceId) throw OtpFailure.sessionChanged;
    if (data
        case {
          'otp': {'code': final String code},
          'remaining_time': final int seconds,
        }
        when OtpChallenge.parseCode(code) != null) {
      if (seconds <= 0) throw OtpFailure.expired;
      // Use the server's relative lifetime, independent of clock skew.
      final challenge = OtpChallenge(
        code: code,
        expiresAt: DateTime.now().add(Duration(seconds: seconds)),
      );
      _challenge = challenge;
      return challenge;
    }
    throw OtpFailure.unavailable;
  }

  @override
  Future<void> checkLogin() async {
    _checkSession(authenticated: false);
    final challenge = _challenge;
    final id = _deviceId;
    if (challenge == null || id == null || challenge.secondsLeft == 0) {
      throw OtpFailure.expired;
    }
    final data = await _post('login', {
      'device_id': id,
      'code': int.parse(challenge.code),
    });
    if (!identical(challenge, _challenge)) throw OtpFailure.sessionChanged;
    if (data case {'token': final String token} when token.trim().isNotEmpty) {
      try {
        await _auth.createOrUpdateToken(
          AuthToken(token: token),
          session: _session,
        );
        _challenge = null;
      } on AuthSessionChanged {
        throw OtpFailure.sessionChanged;
      } on Exception {
        throw OtpFailure.unavailable;
      }
      return;
    }
    throw OtpFailure.unavailable;
  }

  @override
  Future<void> linkDevice(String code) async {
    _checkSession(authenticated: true);
    final value = OtpChallenge.parseCode(code);
    if (value == null) throw OtpFailure.invalid;
    await _post('accept', {'code': value});
  }

  void _checkSession({required bool authenticated}) {
    if (_cancel.isCancelled ||
        !identical(_session, _auth.session) ||
        (_auth.currentToken != null) != authenticated) {
      throw OtpFailure.sessionChanged;
    }
  }

  Future<Object?> _post(String action, Map<String, Object> body) async {
    final Response<Object?> response;
    try {
      response = await _client.post<Object?>(
        '/accounts/otp/$action',
        data: body,
        cancelToken: _cancel,
        options: Options(
          extra: {AuthInterceptor.sessionKey: _session},
          // 401 describes the OTP, not the current user's session.
          validateStatus: (status) =>
              const {200, 401, 404, 422, 429}.contains(status),
        ),
      );
    } on DioException {
      _checkSession(authenticated: action == 'accept');
      throw OtpFailure.unavailable;
    }
    _checkSession(authenticated: action == 'accept');
    return switch (response.statusCode) {
      200 => response.data,
      401 when action == 'accept' => throw OtpFailure.alreadyLinked,
      401 when action == 'login' => throw OtpFailure.waiting,
      404 when action != 'get' => throw OtpFailure.expired,
      422 => throw OtpFailure.invalid,
      429 => throw OtpFailure.rateLimited,
      _ => throw OtpFailure.unavailable,
    };
  }

  @override
  void cancel() {
    _cancel.cancel();
    _challenge = null;
    _deviceId = null;
  }
}
