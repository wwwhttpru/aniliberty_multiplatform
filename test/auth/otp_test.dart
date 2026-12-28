import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/auth/data/repository/otp_repository.dart';
import 'package:aniliberty_multiplatform/src/features/auth/domain/repository/otp.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/otp/otp_link_device_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../account/account_fixture.dart';
import '../catalog/discovery_host.dart';

const _issued = {
  'otp': {'code': '01234'},
  'remaining_time': 30,
};

void main() {
  late AccountFixture account;
  late _Scope scope;

  Future<void> prepare() async {
    account = AccountFixture();
    await account.init();
    scope = _Scope(account);
  }

  test(
    'request and login use one transient device ID and no URL arguments',
    () async {
      await prepare();
      addTearDown(account.dispose);
      account.response = _issued;
      final repository = scope.createOtp();
      addTearDown(repository.cancel);
      final challenge = await repository.requestCode();
      expect(challenge.code, '01234');
      expect(challenge.toString(), isNot(contains(challenge.code)));
      expect(challenge.secondsLeft, inInclusiveRange(29, 30));
      final issue = account.requests.single;
      expect(issue.path, '/accounts/otp/get');
      expect(issue.method, 'POST');
      final device = (issue.data as Map<String, Object>)['device_id'];
      expect(
        device,
        isA<String>().having((id) => id.isNotEmpty, 'not empty', true),
      );
      account.status = 401;
      await expectLater(repository.checkLogin(), throwsA(OtpFailure.waiting));
      expect(account.tokens.value, isNull);
      account
        ..status = 200
        ..response = {'token': 'fixture'};
      await repository.checkLogin();
      final login = account.requests.last;
      expect(login.path, '/accounts/otp/login');
      expect(login.method, 'POST');
      expect(login.data, {'device_id': device, 'code': 1234});
      expect(
        account.requests.every((request) => !request.uri.hasQuery),
        isTrue,
      );
      expect(account.tokens.value, 'fixture');
    },
  );

  test(
    'a cancelled or superseded login cannot replace an existing session',
    () async {
      await prepare();
      addTearDown(account.dispose);
      account.response = _issued;
      final cancelled = scope.createOtp();
      await cancelled.requestCode();
      cancelled.cancel();
      await expectLater(
        cancelled.checkLogin(),
        throwsA(OtpFailure.sessionChanged),
      );
      final old = scope.createOtp();
      addTearDown(old.cancel);
      await old.requestCode();
      await account.login();
      await expectLater(old.checkLogin(), throwsA(OtpFailure.sessionChanged));
      expect(account.requests, hasLength(2));
      expect(account.tokens.value, 'test-token');
    },
  );

  test(
    'only an authenticated account can approve a numeric device code',
    () async {
      await prepare();
      addTearDown(account.dispose);
      final guest = scope.createOtp();
      addTearDown(guest.cancel);
      await expectLater(
        guest.linkDevice('12345'),
        throwsA(OtpFailure.sessionChanged),
      );
      await account.login();
      final approval = scope.createOtp();
      addTearDown(approval.cancel);
      for (final value in ['', '1e4', '001-2', '99999999999999999999']) {
        await expectLater(
          approval.linkDevice(value),
          throwsA(OtpFailure.invalid),
        );
      }
      await expectLater(
        approval.requestCode(),
        throwsA(OtpFailure.sessionChanged),
      );
      expect(account.requests, isEmpty);
    },
  );

  test('approval errors do not invalidate the current account', () async {
    await prepare();
    addTearDown(account.dispose);
    await account.login();
    final approval = scope.createOtp();
    addTearDown(approval.cancel);
    for (final (status, error) in [
      (401, OtpFailure.alreadyLinked),
      (404, OtpFailure.expired),
      (422, OtpFailure.invalid),
      (429, OtpFailure.rateLimited),
      (503, OtpFailure.unavailable),
    ]) {
      account.status = status;
      await expectLater(approval.linkDevice('01234'), throwsA(error));
      expect(account.tokens.value, 'test-token');
    }
    final request = account.requests.last;
    expect(request.path, '/accounts/otp/accept');
    expect(request.data, {'code': 1234});
    expect(request.headers['Authorization'], 'Bearer test-token');
  });

  test(
    'invalid or expired challenges and empty tokens never grant access',
    () async {
      await prepare();
      addTearDown(account.dispose);
      final repository = scope.createOtp();
      addTearDown(repository.cancel);
      account.response = {..._issued, 'remaining_time': 0};
      await expectLater(repository.requestCode(), throwsA(OtpFailure.expired));
      account.response = {
        ..._issued,
        'otp': {'code': 'bad'},
      };
      await expectLater(
        repository.requestCode(),
        throwsA(OtpFailure.unavailable),
      );
      account.response = _issued;
      await repository.requestCode();
      account.response = {'token': ' '};
      await expectLater(
        repository.checkLogin(),
        throwsA(OtpFailure.unavailable),
      );
      account.status = 404;
      await expectLater(repository.checkLogin(), throwsA(OtpFailure.expired));
      expect(account.tokens.value, isNull);
    },
  );

  void deviceWidgetTest(String description, WidgetTesterCallback test) {
    testWidgets(description, (tester) async {
      await prepare();
      try {
        await test(tester);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await account.dispose();
      }
    });
  }

  deviceWidgetTest(
    'a guest deep link requests login without accepting a code',
    (
      tester,
    ) async {
      await tester.pumpWidget(_app(scope, const OtpLinkDeviceScreen()));
      await tester.tap(find.text('Войти в аккаунт'));
      expect(scope.navigation.opened, isTrue);
      expect(find.byType(TextField), findsNothing);
      expect(account.requests, isEmpty);
    },
  );

  deviceWidgetTest(
    'approval requires a separate confirmation and can be declined',
    (
      tester,
    ) async {
      await account.login();
      await tester.pumpWidget(_app(scope, const OtpLinkDeviceScreen()));
      expect(find.textContaining('Не вводите чужой код'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '01234');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.textContaining('код 01234'), findsOneWidget);
      expect(account.requests, isEmpty);
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();
      expect(account.requests, isEmpty);
      await tester.tap(find.text('Привязать'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Это моё устройство'));
      await tester.pumpAndSettle();
      expect(account.requests.single.path, '/accounts/otp/accept');
      expect(find.textContaining('Привязка подтверждена'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    },
  );

  deviceWidgetTest(
    'login requires a tap, expires without polling, refreshes and cancels',
    (tester) async {
      account.response = _issued;
      await _showLogin(tester, scope);
      expect(account.requests, isEmpty);
      await _tap(tester, 'Войти по коду устройства');
      expect(find.text('01234'), findsOneWidget);
      expect(find.textContaining('Код действует ещё'), findsOneWidget);
      await tester.pump(const Duration(seconds: 31));
      expect(find.text('01234'), findsNothing);
      expect(account.requests, hasLength(1));
      expect(find.textContaining('срок действия истёк'), findsOneWidget);
      await _tap(tester, 'Запросить новый код');
      expect(account.requests, hasLength(2));
      expect(
        account.requests.first.data,
        isNot(equals(account.requests.last.data)),
      );
      await _tap(tester, 'Отменить');
      expect(find.byType(TextField), findsNWidgets(2));
      expect(account.tokens.value, isNull);
    },
  );

  deviceWidgetTest(
    'manual verification can retry and finishes the login flow',
    (
      tester,
    ) async {
      account.response = _issued;
      await _showLogin(tester, scope);
      await _tap(tester, 'Войти по коду устройства');
      account.status = 401;
      await _tap(tester, 'Проверить вход');
      expect(find.textContaining('повторите проверку'), findsOneWidget);
      expect(scope.navigation.closed, isFalse);
      account
        ..status = 200
        ..response = {'token': 'fixture'};
      await _tap(tester, 'Проверить вход');
      expect(scope.navigation.closed, isTrue);
      expect(account.tokens.value, 'fixture');
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

Widget _app(_Scope scope, Widget child) =>
    discoveryHost<AuthContainerOutputScope>(scope, child);

Future<void> _showLogin(WidgetTester tester, _Scope scope) async {
  final holder = AuthLoginContainerHolder();
  await holder.create(
    AuthLoginContainerInputScope(
      appUrlConfig: const AppUrlConfigImpl(),
      navigationInteractor: scope.navigation,
      repository: _Credentials(),
    ),
  );
  addTearDown(holder.drop);
  await tester.pumpWidget(
    _app(
      scope,
      AuthLoginScope(
        loginContainerSM: _Login(holder.scope),
        child: const AuthLoginScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final button = find.text(label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

class _Navigation extends Fake implements IAuthNavigationInteractor {
  bool opened = false;
  bool closed = false;
  @override
  void openLogin() => opened = true;
  @override
  void closeLogin() => closed = true;
}

class _Scope extends Fake implements AuthContainerOutputScope {
  final AccountFixture account;
  _Scope(this.account);
  final navigation = _Navigation();
  @override
  IAuthNavigationInteractor get navigationInteractor => navigation;
  @override
  late final authSM = _AuthSM(account.tokens.value != null);
  @override
  IOtpRepository createOtp() =>
      OtpRepository(client: account.coreV2, auth: account.auth);
}

class _AuthSM extends Fake implements AuthSM {
  final bool signedIn;
  _AuthSM(this.signedIn);
  @override
  AuthState get state => signedIn
      ? const AuthState.authenticated()
      : const AuthState.unauthenticated();
  @override
  Stream<AuthState> get stream => const Stream.empty();
}

class _Login extends Fake implements LoginContainerSM {
  @override
  final LoginContainerState state;
  _Login(this.state);
  @override
  Stream<LoginContainerState> get stream => const Stream.empty();
}

class _Credentials extends Fake implements IAuthRepository {
  @override
  Future<bool> readIsAuthenticated() async => false;
}
