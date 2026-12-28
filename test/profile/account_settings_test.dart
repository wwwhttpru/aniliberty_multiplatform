import 'package:aniliberty_multiplatform/src/datasource_v2/user/user.dart';
import 'package:aniliberty_multiplatform/src/features/profile/data/account_repository.dart';
import 'package:aniliberty_multiplatform/src/features/profile/widget/account_sessions.dart';
import 'package:aniliberty_multiplatform/src/features/profile/widget/account_settings_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../account/account_fixture.dart';

void main() {
  late AccountFixture api;
  late AccountRepository repository;
  var refreshes = 0;
  final profile = UserProfileModel(
    id: 1,
    login: 'reader',
    nickname: 'Reader',
    email: 'reader@example.invalid',
    createdAt: DateTime.utc(2025),
    isWithVideoAds: true,
    isWithVideoAdsAlways: false,
  );

  // Keep the auth store and its write queue inside the same fake clock.
  void accountTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      api = AccountFixture();
      try {
        await api.init();
        await api.login();
        repository = AccountRepository(client: api.coreV2, auth: api.auth);
        refreshes = 0;
        await body(tester);
      } finally {
        await api.dispose();
      }
    });
  }

  Future<void> open(WidgetTester tester, AccountSection section) async {
    final body = section == AccountSection.sessions
        ? AccountSessions(repository: repository)
        : AccountPreferences(
            section: section,
            profile: profile,
            repository: repository,
            refresh: () => refreshes++,
            recoverPassword: () {},
          );
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: body)));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  accountTest('a nickname change asks the shared profile to reload', (
    tester,
  ) async {
    await open(tester, AccountSection.account);
    await tap(tester, 'Никнейм');
    await tester.enterText(find.byType(TextFormField), 'Reader2');
    await tap(tester, 'Сохранить');
    expect(api.requests, hasLength(1));
    expect(api.requests.singleOrNull?.data, {'new_nickname': 'Reader2'});
    expect(refreshes, 1);
    expect(find.byType(AlertDialog), findsNothing);
  });

  accountTest('the code step can be opened without resending the email', (
    tester,
  ) async {
    await open(tester, AccountSection.account);
    await tap(tester, 'Электронная почта');
    await tap(tester, 'У меня уже есть код');
    expect(api.requests, isEmpty);
    await tester.enterText(find.byType(TextFormField), '012345');
    await tap(tester, 'Подтвердить');
    expect(api.requests, hasLength(1));
    expect(api.requests.singleOrNull?.data, {'verification_token': '012345'});
    expect(refreshes, 1);
  });

  accountTest('email is refreshed only after successful verification', (
    tester,
  ) async {
    await open(tester, AccountSection.account);
    await tap(tester, 'Электронная почта');
    await tester.enterText(find.byType(TextFormField), 'next@example.invalid');
    await tap(tester, 'Получить код');
    expect(refreshes, 0);
    expect(find.text('Код отправлен на новую почту.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '654321');
    await tap(tester, 'Подтвердить');
    expect(api.requests, hasLength(2));
    expect(refreshes, 1);
  });

  accountTest('all password fields are masked and mismatch stays local', (
    tester,
  ) async {
    await open(tester, AccountSection.account);
    await tap(tester, 'Изменить пароль');
    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(3));
    expect(
      tester
          .widgetList<TextField>(find.byType(TextField))
          .every((field) => field.obscureText),
      isTrue,
    );
    await tester.enterText(fields.at(0), 'old');
    await tester.enterText(fields.at(1), 'new');
    await tester.enterText(fields.at(2), 'different');
    await tester.tap(find.widgetWithText(FilledButton, 'Изменить пароль'));
    await tester.pumpAndSettle();
    expect(find.text('Пароли не совпадают'), findsOneWidget);
    expect(api.requests, isEmpty);
  });

  accountTest('deletion requires an exact confirmation, and cancel is safe', (
    tester,
  ) async {
    await open(tester, AccountSection.account);
    await tap(tester, 'Удалить аккаунт');
    expect(find.textContaining('14 дней'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'wrong');
    await tap(tester, 'Да, удалить');
    expect(find.text('Подтверждение не совпадает'), findsOneWidget);
    await tap(tester, 'Отмена');
    expect(api.requests, isEmpty);
    expect(api.auth.currentToken, isNotNull);
  });

  accountTest('a confirmed deletion is not offered a second time', (
    tester,
  ) async {
    await open(tester, AccountSection.account);
    await tap(tester, 'Удалить аккаунт');
    await tester.enterText(find.byType(TextFormField), profile.login);
    await tap(tester, 'Да, удалить');
    expect(find.text('Заявка на удаление принята'), findsOneWidget);
    expect(find.text('Да, удалить'), findsNothing);
    expect(api.auth.currentToken, isNull);
  });

  accountTest('remote session revocation requires confirmation and refetches', (
    tester,
  ) async {
    const here = {'id': 'local', 'is_current': true};
    api.response = [
      here,
      {
        'id': 'remote',
        'is_current': false,
        'device': {'name': 'Phone'},
      },
    ];
    await open(tester, AccountSection.sessions);
    expect(find.byTooltip('Завершить сеанс'), findsOneWidget);
    await tester.tap(find.byTooltip('Завершить сеанс'));
    await tester.pumpAndSettle();
    expect(api.requests, hasLength(1));
    api.response = [here];
    await tap(tester, 'Завершить');
    expect(api.requests.map((request) => request.method), [
      'GET',
      'DELETE',
      'GET',
    ]);
    expect(find.byTooltip('Завершить сеанс'), findsNothing);
    expect(find.text('Других активных сеансов нет'), findsOneWidget);
  });

  accountTest('bulk revocation can be cancelled on narrow screens', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    api.response = [
      {'id': 42, 'is_current': false},
    ];
    await open(tester, AccountSection.sessions);
    await tap(tester, 'Выйти на других устройствах');
    await tap(tester, 'Отмена');
    expect(api.requests, hasLength(1));
    expect(api.requests.singleOrNull?.method, 'GET');
    expect(tester.takeException(), isNull);
  });

  accountTest(
    'the initial failure can be retried without reopening the screen',
    (tester) async {
      api.status = 503;
      await open(tester, AccountSection.sessions);
      expect(find.textContaining('Проверьте соединение'), findsOneWidget);
      api
        ..status = 200
        ..response = [];
      await tap(tester, 'Обновить список');
      expect(find.text('Других активных сеансов нет'), findsOneWidget);
    },
  );

  accountTest('only advertised placements are writable, then reloaded', (
    tester,
  ) async {
    await open(tester, AccountSection.ads);
    expect(find.byType(SwitchListTile), findsNWidgets(2));
    expect(find.text('Настройка недоступна на сервере'), findsOneWidget);
    await tap(tester, 'Реклама перед каждой серией');
    expect(api.requests, hasLength(1));
    expect(refreshes, 1);
  });

  accountTest('an ambiguous toggle must be reloaded before retrying', (
    tester,
  ) async {
    api.status = 403;
    await open(tester, AccountSection.ads);
    await tap(tester, 'Видеореклама перед просмотром');
    expect(find.text('Открыть настройки на сайте'), findsOneWidget);
    await tap(tester, 'Видеореклама перед просмотром');
    expect(api.requests, hasLength(1));
    await tap(tester, 'Обновить настройки');
    expect(refreshes, 1);
  });
}
