import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/auth/data/data.dart';
import 'package:aniliberty_multiplatform/src/features/auth/data/model/auth_token.dart';
import 'package:aniliberty_multiplatform/src/features/history/data/history_repository.dart';
import 'package:aniliberty_multiplatform/src/features/library/data/library_repository.dart';
import 'package:dio/dio.dart';

final class MemoryStorage implements IKeyValueDB<String> {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> createOrUpdate(String value) async => this.value = value;
  @override
  Future<void> delete() async => value = null;
}

/// Exercises the real authentication interceptor with no outgoing requests.
final class AccountFixture implements AppNetwork {
  final tokens = MemoryStorage();
  final guest = MemoryStorage();
  late final auth = AuthLocalDB(keyValueDB: tokens);
  late final history = HistoryRepository(
    auth: auth,
    storage: guest,
    client: coreV2,
  );
  late final interceptor = AuthInterceptor(appNetwork: this, localDB: auth);
  final requests = <RequestOptions>[];
  int status = 200;
  Object? response;

  @override
  final coreV2 = Dio(BaseOptions(baseUrl: 'https://example.invalid'));

  LibraryRepository get library =>
      LibraryRepository(client: coreV2, session: auth.session);

  Future<void> init() async {
    await auth.init();
    await interceptor.init();
    coreV2.interceptors.add(InterceptorsWrapper(onRequest: _respond));
  }

  Future<void> login() => auth.createOrUpdateToken(
    const AuthToken(token: 'test-token'),
    session: auth.session,
  );

  void _respond(RequestOptions request, RequestInterceptorHandler handler) {
    requests.add(request);
    final result = Response<Object?>(
      requestOptions: request,
      data: response,
      statusCode: status,
    );
    if (!request.validateStatus(status)) {
      handler.reject(
        DioException.badResponse(
          statusCode: status,
          requestOptions: request,
          response: result,
        ),
        true,
      );
      return;
    }
    handler.resolve(result, true);
  }

  Future<void> dispose() async {
    await history.dispose();
    await interceptor.dispose();
    await auth.dispose();
    coreV2.close();
  }
}
