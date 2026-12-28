import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yx_navigation/yx_navigation.dart';

void main() {
  const routes = AuthRoute();
  const root = YxRoute(id: 'root');

  test('login and registration are guest-only but recovery is available from a profile', () {
    final guard = AuthGuard(authSM: _Authenticated(), authRoute: routes);
    GuardResult navigate(YxRoute page) => guard(
      root.toNode(),
      root.toNode(children: [page.toNode()]),
      GuardContext(),
    );
    for (final route in [routes.login, routes.verifyEmail]) {
      expect(navigate(route), const GuardResult.cancel());
    }
    for (final route in [
      routes.forgetPassword,
      routes.resetPassword,
      routes.linkDevice,
    ]) {
      expect(navigate(route), const GuardResult.next());
    }
  });

  test('a cold-start link creates the requested form before the first navigation event', () async {
    final input = _Input();
    RouteNodeReadable start(YxRoute page) =>
        _Routes(root.toNode(children: [page.toNode()]));
    final login = LoginNodeSource(
      nodeReadable: start(routes.login),
      route: routes,
      inputFactory: input,
    );
    final forget = ForgetPasswordNodeSource(
      nodeReadable: start(routes.forgetPassword),
      route: routes,
      inputFactory: input,
    );
    final reset = ResetPasswordNodeSource(
      nodeReadable: start(routes.resetPassword),
      route: routes,
      inputFactory: input,
    );
    addTearDown(login.close);
    addTearDown(forget.close);
    addTearDown(reset.close);
    final ready = Future.wait<Object?>([
      login.stream.firstWhere((value) => value != null),
      forget.stream.firstWhere((value) => value != null),
      reset.stream.firstWhere((value) => value != null),
    ]);
    await login.init();
    await forget.init();
    await reset.init();
    await ready.timeout(const Duration(seconds: 3));
    expect(login.state, isNotNull);
    expect(forget.state, isNotNull);
    expect(reset.state, isNotNull);
  });

  testWidgets(
    'successful recovery in a signed-in profile closes the form instead of opening login',
    (tester) async {
      final input = _Input();
      final holder = AuthResetPasswordContainerHolder();
      await holder.create(input.createResetPassword());
      addTearDown(holder.drop);
      final scope = holder.scope;
      expect(scope, isNotNull);
      scope?.resetPasswordSM.resetPassword(
        token: 'fixture',
        password: 'example',
        passwordConfirmation: 'example',
      );
      await tester.pumpAndSettle();
      expect(input.navigation.actions, ['closeReset']);
    },
  );
}

class _Routes implements RouteNodeReadable {
  @override
  final RouteNode state;
  _Routes(this.state);
  @override
  Stream<RouteNode?> get stream => const Stream.empty();
}

class _Authenticated extends Fake implements AuthSM {
  @override
  AuthState get state => const AuthState.authenticated();
}

class _Input extends Fake implements AuthContainerScope {
  final navigation = _Navigation();
  final repository = _Credentials();
  @override
  AuthLoginContainerInputScope create() => AuthLoginContainerInputScope(
    appUrlConfig: const AppUrlConfigImpl(),
    navigationInteractor: navigation,
    repository: repository,
  );
  @override
  AuthForgetPasswordContainerInputScope createForgetPassword() =>
      AuthForgetPasswordContainerInputScope(
        navigationInteractor: navigation,
        repository: repository,
      );
  @override
  AuthResetPasswordContainerInputScope createResetPassword() =>
      AuthResetPasswordContainerInputScope(
        navigationInteractor: navigation,
        repository: repository,
      );
}

class _Navigation extends Fake implements IAuthNavigationInteractor {
  final actions = <String>[];
  @override
  void openLogin() => actions.add('login');
  @override
  void closeResetPassword() => actions.add('closeReset');
}

class _Credentials extends Fake implements IAuthRepository {
  @override
  Future<bool> readIsAuthenticated() async => true;
  @override
  Future<void> resetPassword({
    required String token,
    required String password,
    required String passwordConfirmation,
  }) async {}
}
