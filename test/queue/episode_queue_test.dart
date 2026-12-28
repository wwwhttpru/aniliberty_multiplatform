import 'dart:async';
import 'dart:convert';

import 'package:aniliberty_multiplatform/src/core/database/base/key_value_db.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/history/domain/playback_history.dart';
import 'package:aniliberty_multiplatform/src/features/history/widget/episode_progress_actions.dart';
import 'package:aniliberty_multiplatform/src/features/queue/domain/episode_queue.dart';
import 'package:aniliberty_multiplatform/src/features/queue/domain/queue_playback.dart';
import 'package:aniliberty_multiplatform/src/features/queue/widget/queue_scope.dart';
import 'package:aniliberty_multiplatform/src/features/queue/widget/queue_screen.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/release/release_episodes_layout.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/router/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_navigation/yx_navigation.dart';

import '../account/account_fixture.dart';
import '../catalog/discovery_host.dart';
import '../catalog/release_fixture.dart';
import '../video_player/playback_fakes.dart';

const _first = QueuedEpisode(
  id: 'one',
  releaseName: 'Первый релиз',
  number: '2.5',
);
const _second = QueuedEpisode(
  id: 'two',
  releaseName: 'Другой релиз',
  number: '3',
);
const _third = QueuedEpisode(
  id: 'three',
  releaseName: 'Первый релиз',
  number: '4',
);

class _Store implements IKeyValueDB<String> {
  String? value;
  bool unavailable = false;
  Completer<void>? wait;
  final started = Completer<void>();

  @override
  Future<void> createOrUpdate(String input) async {
    if (!started.isCompleted) started.complete();
    if (wait case final pending?) await pending.future;
    if (unavailable) throw const FormatException('Test write failure');
    value = input;
  }

  @override
  Future<String?> read() async {
    if (unavailable) throw Exception('Test read failure');
    return value;
  }

  @override
  Future<void> delete() async => value = null;
}

class _Routes extends Fake implements NavigationController {
  RouteNode root = RouteNode.fromRoute(route: const YxRoute(id: 'root'));
  @override
  RouteNode mutate(RouteNode Function(MutableRouteNode) callback) =>
      root = callback(root.toMutable()).toImmutable();
}

class _Missing extends Fake implements IVideoPlayerRepository {
  @override
  Future<TitleRelease> loadReleaseForEpisode(String releaseEpisodeId) async =>
      throw const MissingEpisode();
}

class _Auth extends Fake implements AuthContainerOutputScope {
  @override
  final authSM = _Guest();
  @override
  final HistoryFactory historyFactory;
  _Auth(this.historyFactory);
}

class _Guest extends Fake implements AuthSM {
  @override
  AuthState get state => const AuthState.unauthenticated();
  @override
  Stream<AuthState> get stream => const Stream.empty();
}

void main() {
  test(
    'serialized writes persist the latest order despite delayed storage',
    () async {
      final wait = Completer<void>();
      final store = _Store()..wait = wait;
      final queue = EpisodeQueue(store);
      await queue.load();
      queue.add(_first);
      await store.started.future;
      queue
        ..add(_second)
        ..add(_third)
        ..add(_second)
        ..move(1, 0)
        ..remove(_third.id);
      wait.complete();
      await queue.close();
      final restored = EpisodeQueue(store);
      await restored.load();
      expect(restored.items.map((e) => e.id), ['two', 'one']);
      expect(restored.items.lastOrNull?.number, '2.5');
      await restored.close();
    },
  );

  test(
    'read failure does not overwrite local data, malformed rows are ignored',
    () async {
      final store = _Store()
        ..value = jsonEncode([
          _first,
          _first,
          null,
          {..._second.toJson(), 'id': '../invalid'},
        ])
        ..unavailable = true;
      final queue = EpisodeQueue(store);
      await queue.load();
      expect(queue.available, isFalse);
      queue.add(_third);
      store.unavailable = false;
      await queue.load();
      expect(queue.items.singleOrNull?.id, 'one');
      await queue.close();
    },
  );

  test('queued and normal sessions of one episode have separate routes, including settings', () {
    const route = VideoPlayerRoute();
    final controller = _Routes();
    final nav =
        VideoPlayerNavigationInteractor(
            controller: controller,
            route: route,
          )
          ..openVideoPlayer('one')
          ..openQueueEpisode('one')
          ..openSettings('one');
    expect(
      controller.root.children.map(
        (node) => route.sessionId('one', node.arguments),
      ),
      ['queue:one', 'queue:one'],
    );
    nav.openVideoPlayer('one');
    expect(controller.root.children.singleOrNull?.arguments, {
      route.episodeId: 'one',
    });
  });

  test(
    'player uses queue order instead of the release after completion',
    () async {
      final queue = EpisodeQueue(_Store());
      await queue.load();
      queue
        ..add(_first)
        ..add(_third)
        ..add(_second)
        ..move(2, 1);
      final selected = <String>[];
      final playback = QueuePlayback(
        queue: queue,
        activeId: 'one',
        select: selected.add,
        onEnd: () => fail('not last'),
      );
      final factory = FakeFactory();
      final history = FakeHistory();
      final preferences = fakePreferences();
      final navigation = FakeNavigation();
      final repository = FakeRepository(
        release([episode('one'), episode('three')]),
      );
      final manager = VideoPlayerControllerManager(
        factory: factory,
        preferences: preferences,
      );
      final info = VideoPlayerInfoSM(controllerReadable: manager);
      final title = TitleEpisodeSM(
        episodeId: 'one',
        repository: repository,
        queuePlayback: playback,
      );
      final quality = VideoQualitySM(repository: repository);
      final interactor = PlayerEpisodeInteractor(
        titleEpisodeSM: title,
        videoQualitySM: quality,
        videoPlayerInfoSM: info,
        controllerManager: manager,
        navigation: navigation,
        history: history,
        preferences: preferences,
      );
      await info.init();
      await interactor.init();
      addTearDown(() async {
        await interactor.dispose();
        await info.close();
        await manager.close();
        await title.close();
        await quality.close();
        await queue.close();
      });
      final playing = info.stream.firstWhere((value) => value.isPlaying);
      await quality.read();
      await title.read();
      await playing;
      final session = await factory.opening.future;
      Future<void> seek(int seconds) async {
        final position = Duration(seconds: seconds);
        final ready = info.stream.firstWhere(
          (value) => value.position == position,
        );
        await session.seekTo(position);
        await ready;
      }

      await seek(50);
      expect(history.writes.lastOrNull?.completed, isFalse);
      expect(queue.contains('one'), isTrue);
      await seek(51);
      expect(history.writes.lastOrNull?.completed, isTrue);
      expect(history.writes.lastOrNull?.position, const Duration(seconds: 51));
      expect(queue.contains('one'), isFalse);
      await seek(12);
      expect(history.writes.lastOrNull?.completed, isTrue);
      expect(selected, isEmpty);
      final ended = info.stream.firstWhere((value) => value.isCompleted);
      session
        ..completed = true
        ..publish()
        ..publish();
      await ended;
      expect(selected, ['two']);
      expect(navigation.opened, isEmpty);
      expect(queue.items.map((e) => e.id), ['two', 'three']);
      expect(history.writes.lastOrNull?.position, const Duration(minutes: 1));
      expect(history.writes.lastOrNull?.completed, isTrue);
    },
  );

  test('a shared queue link outside the local list starts from its first item only after playback', () async {
    final queue = EpisodeQueue(_Store());
    await queue.load();
    queue.add(_first);
    final selected = <String>[];
    final playback = QueuePlayback(
      queue: queue,
      activeId: 'shared',
      select: selected.add,
      onEnd: () => fail('list not empty'),
    )..skipMissing();
    expect(selected, isEmpty);
    playback.finish(autoAdvance: true);
    expect(selected, ['one']);
    expect(queue.contains('one'), isTrue);
    await queue.close();
  });

  test('disabled autoplay keeps the next item accessible after removing a completed episode', () async {
    final queue = EpisodeQueue(_Store());
    await queue.load();
    queue
      ..add(_first)
      ..add(_second);
    final selected = <String>[];
    final playback = QueuePlayback(
      queue: queue,
      activeId: 'one',
      select: selected.add,
      onEnd: () => fail('disabled'),
    )..finish(autoAdvance: false);
    expect(queue.contains('one'), isFalse);
    expect(selected, isEmpty);
    playback.playNext();
    expect(selected, ['two']);
    await queue.close();
  });

  test(
    '404 skips a stale item once while a closed session cannot navigate',
    () async {
      final queue = EpisodeQueue(_Store());
      await queue.load();
      queue
        ..add(_first)
        ..add(_second);
      final selected = <String>[];
      final playback = QueuePlayback(
        queue: queue,
        activeId: 'one',
        select: selected.add,
        onEnd: () => fail('not last'),
      );
      final title = TitleEpisodeSM(
        episodeId: 'one',
        repository: _Missing(),
        queuePlayback: playback,
      );
      await title.read();
      expect(selected, ['two']);
      expect(queue.contains('one'), isFalse);
      QueuePlayback(
          queue: queue,
          activeId: 'two',
          select: selected.add,
          onEnd: () => fail('left'),
        )
        ..deactivate()
        ..finish(autoAdvance: true);
      expect(queue.contains('two'), isTrue);
      var exits = 0;
      QueuePlayback(
          queue: queue,
          activeId: 'two',
          select: selected.add,
          onEnd: () => exits++,
        )
        ..finish(autoAdvance: true)
        ..finish(autoAdvance: true);
      expect(exits, 1);
      expect(queue.items, isEmpty);
      await title.close();
      await queue.close();
    },
  );

  testWidgets(
    'menu actions add, launch and remove a real release episode without a login',
    (tester) async {
      final queue = EpisodeQueue(_Store());
      await queue.load();
      final fixture = AccountFixture();
      await fixture.init();
      final opened = <String>[];
      final releaseModel = discoveryRelease(7).copyWith(
        episodesTotal: 1,
        episodes: [
          AnimeReleaseEpisodeModel(
            id: 'one',
            ordinal: 1,
            opening: const AnimeReleaseEpisodeSkips(),
            ending: const AnimeReleaseEpisodeSkips(),
            preview: const PosterPreviewModel(
              optimized: PosterPreviewOptimizedModel(),
            ),
            duration: 120,
            updatedAt: DateTime.utc(2025),
            sortOrder: 1,
          ),
        ],
      );
      await tester.pumpWidget(
        discoveryHost<AuthContainerOutputScope>(
          _Auth(fixture.history),
          QueueScope(
            queue: queue,
            onPlay: opened.add,
            child: ReleaseProgress(
              release: releaseModel,
              child: CustomScrollView(
                slivers: [ReleaseEpisodesLayout(releaseModel: releaseModel)],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in [
        'Добавить в очередь',
        'Смотреть в очереди',
        'Убрать из очереди',
      ]) {
        await tester.tap(find.byTooltip('Действия с эпизодом'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        if (label == 'Добавить в очередь') {
          expect(queue.items.singleOrNull?.releaseName, releaseModel.name.main);
        }
      }
      expect(queue.items, isEmpty);
      expect(opened, ['one']);
      await tester.pumpWidget(const SizedBox.shrink());
      await fixture.dispose();
      await queue.close();
    },
  );

  testWidgets('queue at 320px supports manual reordering, play and removal', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 680);
    addTearDown(tester.view.reset);
    final queue = EpisodeQueue(_Store());
    await queue.load();
    final opened = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: QueueScope(
          queue: queue,
          onPlay: opened.add,
          child: const QueueScreen(),
        ),
      ),
    );
    expect(find.textContaining('Очередь пуста'), findsOneWidget);
    queue
      ..add(_first)
      ..add(_second);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Действия в очереди').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Переместить выше'));
    await tester.pumpAndSettle();
    expect(queue.items.firstOrNull?.id, 'two');
    await tester.tap(find.text('Смотреть по порядку'));
    expect(opened, ['two']);
    await tester.tap(find.byTooltip('Действия в очереди').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Убрать из очереди'));
    await tester.pumpAndSettle();
    expect(queue.items.singleOrNull?.id, 'one');
    await tester.pumpWidget(const SizedBox.shrink());
    await queue.close();
  });

  testWidgets(
    'an open drawer updates at the watched threshold and lets the user choose a different release',
    (tester) async {
      final queue = EpisodeQueue(_Store());
      await queue.load();
      queue
        ..add(_first)
        ..add(_second);
      final selected = <String>[];
      final playback = QueuePlayback(
        queue: queue,
        activeId: 'one',
        select: selected.add,
        onEnd: () => fail('not last'),
      );
      final key = GlobalKey<ScaffoldState>();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            key: key,
            drawer: QueueDrawer(playback: playback),
            body: const SizedBox.expand(),
          ),
        ),
      );
      key.currentState?.openDrawer();
      await tester.pumpAndSettle();
      expect(find.text('Первый релиз'), findsOneWidget);
      playback.markWatched();
      await tester.pumpAndSettle();
      expect(find.text('Первый релиз'), findsNothing);
      expect(selected, isEmpty);
      await tester.tap(find.text('Другой релиз'));
      await tester.pumpAndSettle();
      expect(selected, ['two']);
      expect(key.currentState?.isDrawerOpen, isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
      await queue.close();
    },
  );

  testWidgets('retrying a failed write preserves the visible queue', (
    tester,
  ) async {
    final store = _Store();
    final queue = EpisodeQueue(store);
    await queue.load();
    await tester.pumpWidget(
      MaterialApp(
        home: QueueScope(
          queue: queue,
          onPlay: (_) {},
          child: const QueueScreen(),
        ),
      ),
    );
    store.unavailable = true;
    queue.add(_first);
    await tester.pumpAndSettle();
    expect(find.text('Первый релиз'), findsOneWidget);
    store.unavailable = false;
    await tester.tap(find.text('Не удалось сохранить очередь. Повторить'));
    await tester.pumpAndSettle();
    expect(find.text('Не удалось сохранить очередь. Повторить'), findsNothing);
    expect(store.value, contains('Первый релиз'));
    await tester.pumpWidget(const SizedBox.shrink());
    await queue.close();
  });
}
