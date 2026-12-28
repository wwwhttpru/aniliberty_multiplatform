import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/auth/data/datasource/auth_local_db.dart';
import 'package:dio/dio.dart';

/// {@template auth_interceptor}
/// Interceptor for authentication
/// {@endtemplate}
final class AuthInterceptor extends QueuedInterceptor {
  /// {@macro app_network}
  final AppNetwork _appNetwork;

  /// {@macro i_auth_local_db}
  final IAuthLocalDB _localDB;

  /// {@macro auth_interceptor}
  AuthInterceptor({
    required this._appNetwork,
    required this._localDB,
  });

  /// Initialize auth interceptor
  Future<void> init() {
    _appNetwork.coreV2.interceptors.add(this);
    return Future<void>.value();
  }

  /// Dispose auth interceptor
  Future<void> dispose() {
    _appNetwork.coreV2.interceptors.remove(this);
    return Future<void>.value();
  }

  /// Pins deferred work and retries to their original session.
  static const sessionKey = 'authSession';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final session = _localDB.session;
    final expected = options.extra[sessionKey];
    if (expected != null && !identical(session, expected)) {
      handler.reject(
        DioException.requestCancelled(
          requestOptions: options,
          reason: 'Session changed',
        ),
      );
      return;
    }
    options.extra[sessionKey] = session;
    final token = _localDB.currentToken;
    if (token != null) {
      options.headers['Authorization'] = 'Bearer ${token.token}';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    final session = _localDB.session;
    final active = identical(request.extra[sessionKey], session);
    final status = err.response?.statusCode;
    // Missing timecodes (404) and restricted operations (403) are not logout.
    final deniedProfile =
        status == 403 && request.path == '/accounts/users/me/profile';
    final unauthorized =
        status == 401 && !request.path.startsWith('/accounts/otp/');
    final expired = unauthorized || deniedProfile;
    if (active && expired && _localDB.currentToken != null) {
      try {
        await _localDB.deleteToken(session: session);
      } on Exception catch (error, stack) {
        handler.next(
          DioException(
            requestOptions: request,
            error: error,
            stackTrace: stack,
          ),
        );
        return;
      }
    }
    handler.next(err);
  }
}
