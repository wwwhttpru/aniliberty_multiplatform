import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/more/widget/component/account_section.dart';
import 'package:aniliberty_multiplatform/src/features/profile/profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_scope/yx_scope.dart';

import '../catalog/discovery_host.dart';

void main() {
  testWidgets('Done submits the complete password from grouped login fields', (
    tester,
  ) async {
    final repository = _Repository();
    final navigation = _Navigation();
    final holder = AuthLoginContainerHolder();
    await holder.create(
      AuthLoginContainerInputScope(
        appUrlConfig: const AppUrlConfigImpl(),
        navigationInteractor: navigation,
        repository: repository,
      ),
    );
    addTearDown(holder.drop);
    await tester.pumpWidget(
      _app(
        AuthLoginScope(
          loginContainerSM: _Login(holder.scope),
          child: const AuthLoginScreen(),
        ),
      ),
    );
    final fields = find.byType(TextField);
    expect(tester.widget<TextField>(fields.first).autofillHints, [
      AutofillHints.username,
    ]);
    expect(tester.widget<TextField>(fields.last).autofillHints, [
      AutofillHints.password,
    ]);
    expect(find.byType(AutofillGroup), findsOneWidget);
    await tester.enterText(fields.first, ' user ');
    await tester.enterText(fields.last, ' my secret ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(repository.credentials, ('user', ' my secret '));
    expect(navigation.actions, ['closeLogin']);
  });

  testWidgets('recovery proceeds from email to token to login', (tester) async {
    final repository = _Repository();
    final navigation = _Navigation();
    final request = AuthForgetPasswordContainerHolder();
    await request.create(
      AuthForgetPasswordContainerInputScope(
        repository: repository,
        navigationInteractor: navigation,
      ),
    );
    addTearDown(request.drop);
    await tester.pumpWidget(
      _app(
        AuthForgetPasswordScope(
          forgetPasswordContainerSM: _Forget(request.scope),
          child: const AuthForgetPasswordScreen(),
        ),
      ),
    );
    final fields = find.byType(TextField);
    await tester.enterText(fields, 'user@example.test');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(repository.email, 'user@example.test');
    expect(navigation.actions, ['resetPassword']);

    final reset = AuthResetPasswordContainerHolder();
    await reset.create(
      AuthResetPasswordContainerInputScope(
        repository: repository,
        navigationInteractor: navigation,
      ),
    );
    addTearDown(reset.drop);
    await tester.pumpWidget(
      _app(
        AuthResetPasswordScope(
          resetPasswordContainerSM: _Reset(reset.scope),
          child: const AuthResetPasswordScreen(),
        ),
      ),
    );
    expect(fields, findsNWidgets(3));
    expect(tester.widget<TextField>(fields.first).autofillHints, [
      AutofillHints.oneTimeCode,
    ]);
    expect(tester.widget<TextField>(fields.last).autofillHints, [
      AutofillHints.newPassword,
    ]);
    await tester.enterText(fields.first, ' code ');
    await tester.enterText(fields.at(1), ' spaced password ');
    await tester.enterText(fields.last, 'spaced password');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(repository.reset, isNull);
    await tester.enterText(fields.last, ' spaced password ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(repository.reset, (
      'code',
      ' spaced password ',
      ' spaced password ',
    ));
    expect(navigation.actions, ['resetPassword', 'login']);
  });

  testWidgets('failed logout shows an error and re-enables the action', (
    tester,
  ) async {
    final profile = _Profile();
    addTearDown(profile.logOutSM.close);
    await tester.pumpWidget(
      discoveryHost<AuthContainerOutputScope>(
        _Auth(profile),
        const AccountSection(),
      ),
    );
    await tester.tap(find.text('Выход'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Не удалось выйти'), findsOneWidget);
    expect(tester.widget<ListTile>(find.byType(ListTile)).enabled, isTrue);
  });
}

Widget _app(Widget child) => MaterialApp(home: AdaptiveScope(child: child));

class _Repository extends Fake implements IAuthRepository {
  (String, String)? credentials;
  (String, String, String)? reset;
  String? email;
  @override
  Future<bool> readIsAuthenticated() async => false;
  @override
  Future<void> login({required String login, required String password}) async {
    credentials = (login, password);
  }

  @override
  Future<void> forgetPassword({required String email}) async {
    this.email = email;
  }

  @override
  Future<void> resetPassword({
    required String token,
    required String password,
    required String passwordConfirmation,
  }) async {
    reset = (token, password, passwordConfirmation);
  }

  @override
  Future<void> logout() async => throw Exception('offline');
}

class _Navigation extends Fake implements IAuthNavigationInteractor {
  final actions = <String>[];
  @override
  void closeLogin() => actions.add('closeLogin');
  @override
  void openLogin() => actions.add('login');
  @override
  void openResetPassword() => actions.add('resetPassword');
}

class _Login extends Fake implements LoginContainerSM {
  @override
  final LoginContainerState state;
  _Login(this.state);
  @override
  Stream<LoginContainerState> get stream => const Stream.empty();
}

class _Forget extends Fake implements ForgetPasswordContainerSM {
  @override
  final ForgetPasswordContainerState state;
  _Forget(this.state);
  @override
  Stream<ForgetPasswordContainerState> get stream => const Stream.empty();
}

class _Reset extends Fake implements ResetPasswordContainerSM {
  @override
  final ResetPasswordContainerState state;
  _Reset(this.state);
  @override
  Stream<ResetPasswordContainerState> get stream => const Stream.empty();
}

class _Auth extends Fake implements AuthContainerOutputScope {
  @override
  final AuthSM authSM = _AuthSM();
  @override
  final ProfileContainerHolder profileContainerHolder;
  _Auth(_Profile profile) : profileContainerHolder = _ProfileHolder(profile);
}

class _AuthSM extends Fake implements AuthSM {
  @override
  AuthState get state => const AuthState.authenticated();
  @override
  Stream<AuthState> get stream => const Stream.empty();
}

class _ProfileHolder extends ProfileContainerHolder {
  final ProfileContainerOutputScope _profile;
  _ProfileHolder(this._profile);
  @override
  ProfileContainerOutputScope get scope => _profile;
  @override
  ScopeState<ProfileContainerOutputScope> get state =>
      ScopeState.available(scope: _profile);
}

class _Profile extends Fake implements ProfileContainerOutputScope, IProfileWM {
  @override
  final LogOutSM logOutSM = LogOutSM(repository: _Repository());
  @override
  IProfileWM get profileWM => this;
  @override
  void logOut() => logOutSM.logOut();
}
