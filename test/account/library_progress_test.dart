import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/history/data/history_repository.dart';
import 'package:aniliberty_multiplatform/src/features/history/domain/playback_history.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/library_progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/discovery_host.dart';
import 'account_fixture.dart';

class _Auth extends Fake implements AuthContainerOutputScope {
  @override
  final HistoryFactory historyFactory;
  _Auth(this.historyFactory);
}

const _episodes = [
  (id: 'ep1', ordinal: 1.0, duration: Duration(seconds: 120)),
  (id: 'ep2', ordinal: 1.5, duration: Duration(seconds: 60)),
  (id: 'ep3', ordinal: 2.0, duration: Duration(seconds: 1)),
  (id: 'ep4', ordinal: 3.0, duration: Duration.zero),
];

LibraryItem _release({int id = 1, bool ongoing = true, int? total = 8}) =>
    LibraryItem(
      id: id,
      title: 'Релиз $id',
      episodes: _episodes,
      episodesTotal: total,
      isOngoing: ongoing,
    );

Future<AccountFixture> _open(
  WidgetTester tester, {
  required Object response,
  bool editable = true,
  int rows = 1,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(320, 680);
  addTearDown(tester.view.reset);
  final fixture = AccountFixture();
  await fixture.init();
  await fixture.login();
  fixture.response = response;
  await tester.pumpWidget(
    discoveryHost<AuthContainerOutputScope>(
      _Auth(fixture.history),
      ListView(
        children: [
          LibraryProgressScope(
            child: Column(
              children: [
                for (var index = 0; index < rows; index++)
                  LibraryProgress(
                    item: _release(id: index + 1),
                    allowChanges: editable,
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

Future<void> _toggle(
  WidgetTester tester, {
  required bool watched,
  bool cancel = false,
}) async {
  await tester.tap(find.byTooltip('Отметки просмотра'));
  await tester.pumpAndSettle();
  await tester.tap(
    find.text(
      watched
          ? 'Отметить все эпизоды просмотренными'
          : 'Снять все отметки о просмотре',
    ),
  );
  await tester.pumpAndSettle();
  expect(find.text('Релиз 1'), findsOneWidget);
  await tester.tap(
    find.text(
      cancel
          ? 'Отмена'
          : watched
          ? 'Отметить'
          : 'Снять отметки',
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('only an ongoing tail after the latest watched episode is fresh', () {
    expect(libraryProgress(_release(), {}), (watched: 0, fresh: 0));
    expect(libraryProgress(_release(), {'ep1', 'ep3'}), (watched: 2, fresh: 1));
    expect(libraryProgress(_release(total: null), {'ep1'}), (
      watched: 1,
      fresh: 3,
    ));
    expect(libraryProgress(_release(ongoing: false), {'ep2'}), (
      watched: 1,
      fresh: 0,
    ));
    expect(libraryProgress(_release(total: 4), {'ep1'}), (
      watched: 1,
      fresh: 0,
    ));
    expect(libraryProgress(_release(), {'ep4'}), (watched: 1, fresh: 0));
  });

  test('account timecodes parse compact arrays and reject invalid data or sessions', () async {
    final fixture = AccountFixture();
    await fixture.init();
    addTearDown(fixture.dispose);
    final guest = fixture.history.create();
    await guest.record(
      episodeId: 'guest',
      releaseAlias: 'guest',
      releaseName: 'Guest',
      ordinal: 1,
      position: const Duration(seconds: 60),
      duration: const Duration(seconds: 60),
      completed: true,
    );
    expect(await guest.watchedEpisodeIds(), {'guest'});
    expect(fixture.requests, isEmpty);
    await fixture.login();
    await expectLater(
      guest.watchedEpisodeIds(),
      throwsA(isA<HistorySessionExpired>()),
    );
    final session = fixture.history.create();
    fixture.response = [
      ['ep1', 12.5, true],
      ['ep2', 1, false],
      ['ep3', 2, true],
      ['ep3', 3, false],
    ];
    expect(await session.watchedEpisodeIds(), {'ep1'});
    expect(
      fixture.requests.singleOrNull?.path,
      '/accounts/users/me/views/timecodes',
    );
    expect(fixture.requests.singleOrNull?.method, 'GET');
    for (final data in [
      ['ep1', null, true],
      ['ep2', -1, true],
      ['ep3', 3, 'true'],
      ['', 0, false],
    ]) {
      fixture.response = [data];
      await expectLater(session.watchedEpisodeIds(), throwsFormatException);
    }
  });

  testWidgets('empty lists never require a history provider', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: LibraryProgressScope(
            child: LibraryProgress(
              item: LibraryItem(id: 1, title: 'Пусто'),
              allowChanges: true,
            ),
          ),
        ),
      ),
    );
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.byTooltip('Отметки просмотра'), findsNothing);
  });

  testWidgets(
    'first populated page starts one read and subsequent filters reuse it',
    (tester) async {
      final fixture = AccountFixture();
      await fixture.init();
      await fixture.login();
      fixture.response = [
        ['ep1', 50, true],
      ];
      final item = ValueNotifier(const LibraryItem(id: 1, title: 'Нет серий'));
      await tester.pumpWidget(
        discoveryHost<AuthContainerOutputScope>(
          _Auth(fixture.history),
          LibraryProgressScope(
            child: ValueListenableBuilder(
              valueListenable: item,
              builder: (_, value, _) =>
                  LibraryProgress(item: value, allowChanges: false),
            ),
          ),
        ),
      );
      expect(fixture.requests, isEmpty);
      item.value = _release();
      await tester.pumpAndSettle();
      expect(find.text('Просмотрено 1 из 4'), findsOneWidget);
      item.value = _release(id: 2);
      await tester.pumpAndSettle();
      expect(fixture.requests, hasLength(1));
      await tester.pumpWidget(const SizedBox.shrink());
      item.dispose();
      await fixture.dispose();
    },
  );

  testWidgets(
    'twenty favorites share one request and refresh on return from playback',
    (tester) async {
      final fixture = await _open(
        tester,
        editable: false,
        rows: 20,
        response: [
          ['ep1', 120, true],
          ['ep2', 20, false],
        ],
      );
      expect(fixture.requests, hasLength(1));
      expect(find.text('Просмотрено 1 из 4'), findsNWidgets(20));
      expect(find.text('3 новые'), findsNWidgets(20));
      expect(find.byTooltip('Отметки просмотра'), findsNothing);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      final route = navigator.push<void>(
        MaterialPageRoute(builder: (_) => const Scaffold()),
      );
      await tester.pumpAndSettle();
      fixture.response = [
        ['ep1', 120, true],
        ['ep3', 1, true],
      ];
      navigator.pop();
      await tester.pumpAndSettle();
      await route;
      expect(fixture.requests, hasLength(2));
      expect(find.text('Просмотрено 2 из 4'), findsNWidgets(20));
      expect(find.text('1 новая'), findsNWidgets(20));
      await fixture.dispose();
    },
  );

  testWidgets(
    'bulk completion only posts missing rows using the site time convention',
    (tester) async {
      final fixture = await _open(
        tester,
        response: [
          ['ep1', 119, true],
          ['ep2', 20, false],
        ],
      );
      expect(find.text('1 из 4 вышедших'), findsOneWidget);
      expect(find.text('Всего 8'), findsOneWidget);
      await _toggle(tester, watched: true, cancel: true);
      expect(fixture.requests, hasLength(1));
      await _toggle(tester, watched: true);
      expect(fixture.requests.map((request) => request.method), [
        'GET',
        'POST',
      ]);
      expect(fixture.requests.lastOrNull?.data, [
        {'release_episode_id': 'ep2', 'time': 59, 'is_watched': true},
        {'release_episode_id': 'ep3', 'time': 0, 'is_watched': true},
        {'release_episode_id': 'ep4', 'time': 0, 'is_watched': true},
      ]);
      expect(find.text('4 из 4 вышедших'), findsOneWidget);
      expect(find.text('3 новые'), findsNothing);
      await fixture.dispose();
    },
  );

  testWidgets(
    'unmarking preserves unfinished timecodes and requests confirmation',
    (tester) async {
      final fixture = await _open(
        tester,
        response: [
          ['ep1', 119, true],
          ['ep2', 20, false],
          ['ep3', 1, true],
        ],
      );
      await _toggle(tester, watched: false, cancel: true);
      expect(fixture.requests, hasLength(1));
      await _toggle(tester, watched: false);
      expect(fixture.requests.map((request) => request.method), [
        'GET',
        'DELETE',
      ]);
      expect(fixture.requests.lastOrNull?.data, [
        {'release_episode_id': 'ep1'},
        {'release_episode_id': 'ep3'},
      ]);
      expect(find.text('0 из 4 вышедших'), findsOneWidget);
      await fixture.dispose();
    },
  );

  testWidgets(
    'one retry for a failed read and no false success on a failed write',
    (tester) async {
      final fixture = await _open(tester, response: ['invalid']);
      expect(find.byTooltip('Отметки просмотра'), findsNothing);
      fixture.response = [];
      await tester.tap(find.text('Не удалось загрузить отметки. Повторить'));
      await tester.pumpAndSettle();
      expect(fixture.requests, hasLength(2));
      fixture.status = 500;
      await _toggle(tester, watched: true);
      expect(
        find.text('Не удалось изменить отметки просмотра'),
        findsOneWidget,
      );
      expect(find.text('0 из 4 вышедших'), findsOneWidget);
      expect(find.byTooltip('Отметки просмотра'), findsOneWidget);
      await fixture.dispose();
    },
  );
}
