import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/auth/data/repository/email_verification_repository.dart';
import 'package:aniliberty_multiplatform/src/features/auth/domain/repository/email_verification.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/verify_email/verify_email_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../account/account_fixture.dart';
import '../catalog/discovery_host.dart';

void main() {
  test(
    'verification only sends a guest request with a non-empty body token',
    () async {
      final fixture = AccountFixture();
      await fixture.init();
      addTearDown(fixture.dispose);
      final client = _Scope(fixture).createEmailVerification();
      addTearDown(client.cancel);
      await expectLater(
        client.verify('   '),
        throwsA(VerificationFailure.invalidCode),
      );
      expect(fixture.requests, isEmpty);
      fixture.status = 204;
      await client.verify('  test-code  ');
      final request = fixture.requests.single;
      expect(request.path, '/accounts/users/auth/registration/verify');
      expect(request.method, 'POST');
      expect(request.uri.query, isEmpty);
      expect(request.headers.containsKey('Origin'), isFalse);
      expect(request.headers.containsKey('Authorization'), isFalse);
      expect(request.data, {'token': 'test-code'});
      expect(fixture.tokens.value, isNull);
      await fixture.login();
      await expectLater(
        client.verify('other'),
        throwsA(VerificationFailure.sessionChanged),
      );
      expect(fixture.requests, hasLength(1));
    },
  );

  test(
    'network, rate limit and server-side validation failures stay distinct',
    () async {
      final fixture = AccountFixture();
      await fixture.init();
      addTearDown(fixture.dispose);
      final client = _Scope(fixture).createEmailVerification();
      addTearDown(client.cancel);
      for (final (status, error) in [
        (403, VerificationFailure.restricted),
        (422, VerificationFailure.invalidCode),
        (429, VerificationFailure.rateLimited),
        (503, VerificationFailure.unavailable),
      ]) {
        fixture.status = status;
        await expectLater(client.verify('code'), throwsA(error));
      }
      fixture
        ..status = 200
        ..response = {'success': false};
      await expectLater(
        client.verify('code'),
        throwsA(VerificationFailure.unavailable),
      );
      client.cancel();
      await expectLater(
        client.verify('code'),
        throwsA(VerificationFailure.sessionChanged),
      );
    },
  );

  testWidgets(
    'email confirmation retries after rejection and continues to login',
    (tester) async {
      final fixture = AccountFixture();
      await fixture.init();
      try {
        final scope = _Scope(fixture);
        await tester.pumpWidget(
          discoveryHost<AuthContainerOutputScope>(
            scope,
            const VerifyEmailScreen(),
          ),
        );
        final field = find.byType(TextField);
        expect(tester.widget<TextField>(field).autofillHints, [
          AutofillHints.oneTimeCode,
        ]);
        await tester.tap(find.text('Подтвердить почту'));
        await tester.pumpAndSettle();
        expect(fixture.requests, isEmpty);
        fixture.status = 403;
        await tester.enterText(field, 'confirmation-code');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(find.text('Подтвердить на сайте'), findsOneWidget);
        fixture.status = 200;
        await tester.tap(find.text('Подтвердить почту'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Почта подтверждена'), findsOneWidget);
        expect(field, findsNothing);
        await tester.tap(find.text('Войти'));
        expect(scope.navigation.loggedIn, true);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await fixture.dispose();
      }
    },
  );
}

class _Scope extends Fake implements AuthContainerOutputScope {
  final AccountFixture fixture;
  _Scope(this.fixture);
  final navigation = _Navigation();
  @override
  IAuthNavigationInteractor get navigationInteractor => navigation;
  @override
  IEmailVerification createEmailVerification() =>
      EmailVerificationRepository(client: fixture.coreV2, auth: fixture.auth);
}

class _Navigation extends Fake implements IAuthNavigationInteractor {
  bool loggedIn = false;
  @override
  void openLogin() => loggedIn = true;
}
