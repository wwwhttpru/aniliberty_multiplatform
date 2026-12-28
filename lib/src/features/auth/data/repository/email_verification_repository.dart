import 'package:aniliberty_multiplatform/src/features/auth/data/datasource/auth_local_db.dart';
import 'package:aniliberty_multiplatform/src/features/auth/data/interceptor/auth_interceptor.dart';
import 'package:aniliberty_multiplatform/src/features/auth/domain/repository/email_verification.dart';
import 'package:dio/dio.dart';

/// The public registration form posts the code in the body and completes a
/// browser session. This request does not authenticate the native client.
final class EmailVerificationRepository implements IEmailVerification {
  final Dio _client;
  final IAuthLocalDB _auth;
  final Object _session;
  final _cancel = CancelToken();

  EmailVerificationRepository({
    required this._client,
    required IAuthLocalDB auth,
  }) : _auth = auth,
       _session = auth.session;

  @override
  Future<void> verify(String code) async {
    _checkGuest();
    final value = code.trim();
    if (value.isEmpty) throw VerificationFailure.invalidCode;
    try {
      final result = await _client.post<Object?>(
        '/accounts/users/auth/registration/verify',
        data: {'token': value},
        cancelToken: _cancel,
        options: Options(
          extra: {AuthInterceptor.sessionKey: _session},
          followRedirects: false,
        ),
      );
      _checkGuest();
      // A server-side redirect to the website must not count as verification.
      final type = result.headers.value(Headers.contentTypeHeader) ?? '';
      if (type.toLowerCase().startsWith('text/html')) {
        throw VerificationFailure.unavailable;
      }
      if (result.data case {'success': false}) {
        throw VerificationFailure.unavailable;
      }
    } on DioException catch (error) {
      _checkGuest();
      throw switch (error.response?.statusCode) {
        400 || 401 || 404 || 410 || 422 => VerificationFailure.invalidCode,
        403 => VerificationFailure.restricted,
        429 => VerificationFailure.rateLimited,
        _ => VerificationFailure.unavailable,
      };
    }
  }

  void _checkGuest() {
    if (_cancel.isCancelled ||
        _auth.currentToken != null ||
        !identical(_session, _auth.session)) {
      throw VerificationFailure.sessionChanged;
    }
  }

  @override
  void cancel() => _cancel.cancel();
}
