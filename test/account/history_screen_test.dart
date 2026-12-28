import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/app/app.dart';
import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/history/domain/playback_history.dart';
import 'package:aniliberty_multiplatform/src/features/history/widget/history_screen.dart';
import 'package:aniliberty_multiplatform/src/features/more/router/more_route.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_navigation/yx_navigation.dart';
import 'package:yx_scope/yx_scope.dart';
import 'package:yx_scope_flutter/yx_scope_flutter.dart';

import 'account_fixture.dart';

void main() {
  test('account counts are optional and invalid totals are ignored', () async {
    final fixture = AccountFixture();
    addTearDown(fixture.dispose);
    await fixture.init();
    await fixture.login();
    final history = fixture.history.create();
    fixture.response = _response(
      counts: {
        'today': 6,
        'watched': 0,
        'unwatched': -1,
        'month': '7',
      },
    );
    expect((await history.load(page: 1)).counts, {'today': 6, 'watched': 0});
    fixture.response = _response();
    expect((await history.load(page: 1)).counts, isEmpty);
  });

  test('guest counts apply only the opposite filter across pages', () async {
    final fixture = AccountFixture();
    addTearDown(fixture.dispose);
    await fixture.init();
    final history = fixture.history.create();
    final now = DateTime.now().toUtc();
    await history.save([
      for (var i = 0; i < 25; i++) _entry('ep-$i', now),
      _entry('finished', now, completed: true),
      _entry('earlier', now.subtract(const Duration(days: 3))),
    ]);
    final page = await history.load(
      page: 2,
      period: HistoryPeriod.today,
      watched: false,
    );
    expect(page.entries.single.episodeId, 'ep-24');
    expect(page.counts, {
      'today': 25,
      'yesterday': 0,
      'week': 26,
      'month': 26,
      'watched': 1,
      'unwatched': 25,
    });
    expect(fixture.requests, isEmpty);
  });

  _testScreen('finish in continue updates both lists and hides the action', (
    tester,
    fixture,
  ) async {
    final history = fixture.history.create();
    await history.save([_entry('ep', DateTime.now())]);
    final app = await _open(tester, fixture);
    expect(find.textContaining('0:12 из 24:00'), findsOneWidget);
    expect(find.text('Недосмотренные · 1'), findsOneWidget);
    await _tap(tester, find.byTooltip('Действия с эпизодом').first);
    await _tap(tester, find.text('Я досмотрел'));
    expect(find.text('Продолжить просмотр'), findsNothing);
    expect(find.textContaining('Серия 1.5 · Просмотрено'), findsOneWidget);
    expect(find.text('Досмотренные · 1'), findsOneWidget);
    final entry = (await history.load(page: 1)).entries.single;
    expect(entry.position, entry.duration);
    await _tap(tester, find.byTooltip('Действия с эпизодом'));
    expect(find.text('Я досмотрел'), findsNothing);
    await _tap(tester, find.text('Открыть релиз'));
    expect(app.releases.openedRelease, 'show');
    expect(fixture.requests, isEmpty);
  });

  _testScreen('finishing the only unfinished item on page two returns to one', (
    tester,
    fixture,
  ) async {
    final history = fixture.history.create();
    await history.save([
      for (var i = 0; i < 25; i++) _entry('ep-$i', DateTime.now()),
    ]);
    final app = await _open(
      tester,
      fixture,
      arguments: {'status': 'unwatched', 'page': '2'},
    );
    expect(find.text('Страница 2'), findsOneWidget);
    await _tap(tester, find.byTooltip('Действия с эпизодом').last);
    await _tap(tester, find.text('Я досмотрел'));
    expect(app.arguments, {'status': 'unwatched'});
    expect(find.text('Недосмотренные · 24'), findsOneWidget);
    expect(find.text('Страница 2'), findsNothing);
    expect((await history.progress('show'))['ep-24']?.completed, isTrue);
    expect(tester.takeException(), isNull);
  });

  _testScreen('empty filtered history resets both filters then opens catalog', (
    tester,
    fixture,
  ) async {
    final app = await _open(
      tester,
      fixture,
      arguments: {'period': 'month', 'status': 'watched'},
    );
    expect(find.text('Открыть каталог'), findsNothing);
    await _tap(tester, find.text('Сбросить всё'));
    expect(app.arguments, isEmpty);
    expect(find.text('Сбросить всё'), findsNothing);
    await _tap(tester, find.text('Открыть каталог'));
    expect(
      app.route.findByRoute(const AppRoute().tabBar)?.children.last.route,
      const AppRoute().catalogTab,
    );
    expect(tester.takeException(), isNull);
  });

  _testScreen('remove and undo restore the precise checkpoint', (
    tester,
    fixture,
  ) async {
    final history = fixture.history.create();
    await history.save([_entry('ep', DateTime.now())]);
    await _open(tester, fixture);
    await _tap(tester, find.byTooltip('Действия с эпизодом').last);
    await _tap(tester, find.text('Убрать из истории'));
    expect(find.text('В истории пока нет серий'), findsOneWidget);
    await _tap(tester, find.text('Отменить'));
    expect(
      await history.resumePosition('ep'),
      const Duration(milliseconds: 12500),
    );
    expect(find.text('Продолжить просмотр'), findsOneWidget);
  });

  _testScreen('failed reads can be retried independently on a small screen', (
    tester,
    fixture,
  ) async {
    await fixture.login();
    fixture.status = 500;
    await _open(tester, fixture, narrow: true);
    expect(fixture.requests, hasLength(2));
    fixture
      ..status = 200
      ..response = _response();
    await _tap(tester, find.textContaining('Не удалось загрузить историю'));
    expect(fixture.requests, hasLength(3));
    expect(fixture.requests.last.path, endsWith('/history'));
    await _tap(tester, find.text('Загрузить «Продолжить просмотр» ещё раз'));
    expect(fixture.requests, hasLength(4));
    expect(fixture.requests.last.path, endsWith('/continue'));
    expect(find.text('Продолжить просмотр'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  _testScreen('a failed write keeps both entries without repeating reads', (
    tester,
    fixture,
  ) async {
    await fixture.login();
    fixture.response = _response();
    await _open(tester, fixture);
    fixture.status = 500;
    await _tap(tester, find.byTooltip('Действия с эпизодом').last);
    await _tap(tester, find.text('Я досмотрел'));
    expect(
      find.text('Не удалось отметить серию просмотренной'),
      findsOneWidget,
    );
    expect(find.text('Продолжить просмотр'), findsOneWidget);
    expect(find.textContaining('0:12 из 24:00'), findsOneWidget);
    expect(fixture.requests, hasLength(3));
    expect(fixture.requests.last.data, [
      {'release_episode_id': 'ep', 'time': 1440.0, 'is_watched': true},
    ]);
  });

  _testScreen('failed removal in continue retains the original progress', (
    tester,
    fixture,
  ) async {
    await fixture.login();
    fixture.response = _response(counts: {'today': 17, 'unwatched': 104});
    await _open(tester, fixture, narrow: true);
    fixture.status = 500;
    await _tap(tester, find.byTooltip('Действия с эпизодом').first);
    await _tap(tester, find.text('Убрать из истории'));
    expect(find.text('Не удалось убрать эпизод из истории'), findsOneWidget);
    expect(find.text('Отменить'), findsNothing);
    expect(find.textContaining('0:12 из 24:00'), findsOneWidget);
    expect(find.text('Недосмотренные · 104'), findsOneWidget);
    expect(fixture.requests.last.method, 'DELETE');
    expect(tester.takeException(), isNull);
  });
}

Map<String, Object> _response({Map<String, Object>? counts}) => {
  'data': [
    {
      'release_episode_id': 'ep',
      'updated_at': '2026-01-05T12:56:31Z',
      'time': 12.5,
      'is_watched': false,
      'release_episode': {
        'ordinal': 1.5,
        'duration': 1440,
        'release': {
          'alias': 'show',
          'name': {'main': 'Example'},
        },
      },
    },
  ],
  'meta': {
    'pagination': {'total_pages': 1},
    if (counts != null) 'counts': counts,
  },
};

PlaybackEntry _entry(String id, DateTime date, {bool completed = false}) =>
    PlaybackEntry(
      episodeId: id,
      releaseAlias: 'show',
      releaseName: 'Example',
      ordinal: 1.5,
      position: const Duration(milliseconds: 12500),
      duration: const Duration(minutes: 24),
      completed: completed,
      updatedAt: date,
    );

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<_App> _open(
  WidgetTester tester,
  AccountFixture fixture, {
  Map<String, String> arguments = const {},
  bool narrow = false,
}) async {
  if (narrow) {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 420);
    addTearDown(tester.view.reset);
  }
  final app = _App(arguments);
  final auth = _Auth(fixture);
  await tester.pumpWidget(
    ScopeProvider<AppContainerOutputScope>(
      holder: ScopeStateHolder(ScopeState.available(scope: app)),
      child: ScopeProvider<AuthContainerOutputScope>(
        holder: ScopeStateHolder(ScopeState.available(scope: auth)),
        child: ScopeProvider<ReleasesContainerOutputScope>(
          holder: ScopeStateHolder(ScopeState.available(scope: app.releases)),
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(narrow ? 1.6 : 1),
              ),
              child: child ?? const SizedBox.shrink(),
            ),
            home: AdaptiveScope(child: HistoryScreen(arguments: arguments)),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return app;
}

class _App extends Fake
    implements
        AppContainerOutputScope,
        NavigationContainerOutputScope,
        ModuleNavigationContainer,
        NavigationController {
  final releases = _Releases();
  RouteNode route;
  _App(Map<String, String> arguments)
    : route = const AppRoute().root.toNode(
        children: [
          MoreRoute(moreTab: const AppRoute().moreTab).history
              .toNode(arguments: arguments),
        ],
      );

  Map<String, String> get arguments => route.children.last.arguments;
  @override
  NavigationContainerOutputScope get navigationScope => this;
  @override
  ModuleNavigationContainer get moduleNavigationContainer => this;
  @override
  NavigationController get navigationController => this;
  @override
  RouteNode mutate(RouteNode Function(MutableRouteNode) callback) =>
      route = callback(route.toMutable());
}

class _Auth extends Fake implements AuthContainerOutputScope, AuthSM {
  @override
  final HistoryFactory historyFactory;
  @override
  final AuthState state;
  _Auth(AccountFixture fixture)
    : historyFactory = fixture.history,
      state = fixture.auth.currentToken == null
          ? const AuthState.unauthenticated()
          : const AuthState.authenticated();
  @override
  AuthSM get authSM => this;
  @override
  Stream<AuthState> get stream => const Stream.empty();
}

class _Releases extends Fake
    implements ReleasesContainerOutputScope, IReleasesNavigationInteractor {
  String? openedRelease;
  @override
  IReleasesNavigationInteractor get navigationInteractor => this;
  @override
  void openRelease(String aliasOrId) => openedRelease = aliasOrId;
}

void _testScreen(
  String description,
  Future<void> Function(WidgetTester, AccountFixture) run,
) {
  testWidgets(description, (tester) async {
    final fixture = AccountFixture();
    await fixture.init();
    try {
      await run(tester, fixture);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await fixture.dispose();
    }
  });
}
