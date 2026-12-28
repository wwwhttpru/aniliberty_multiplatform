import 'package:aniliberty_multiplatform/src/features/video_player/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/widget_model/video_player_control_widget_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'playback_fakes.dart';

class _FullScreen extends Fake implements IFullScreenService {}

void main() {
  final uri = Uri.parse('https://example.test/stream.m3u8');

  test('quality selection skips invalid and missing URLs', () {
    const hls = PlayerHls(
      fhd: 'file:///test',
      hd: '',
      sd: 'https://example.test/480',
    );
    expect(VideoQuality.fhd.resolve(hls), VideoQuality.sd);
  });

  test('special episodes keep their fractional ordinal', () {
    expect(formatOrdinal(12.5), '12.5');
    expect(formatOrdinal(12), '12');
  });

  for (final reason in PlaybackRestriction.values) {
    test(
      'direct episode access respects ${reason.name} before lookup',
      () async {
        final title = TitleEpisodeSM(
          episodeId: '1',
          repository: FakeRepository(release([], restriction: reason)),
        );
        addTearDown(title.close);
        await title.read();
        expect(title.state, TitleEpisodeState.restricted(reason: reason));
      },
    );
  }

  test('episode metadata can be reloaded after a failure', () async {
    final repository = FakeRepository(release([episode('1')]))
      ..unavailable = true;
    final title = TitleEpisodeSM(episodeId: '1', repository: repository);
    addTearDown(title.close);
    await title.read();
    expect(title.state.isError, isTrue);
    repository.unavailable = false;
    await title.read();
    expect(title.state.episodeOrNull?.uuid, '1');
  });

  group('Playback session', () {
    late FakeFactory factory;
    late PlaybackPreferences preferences;
    late VideoPlayerControllerManager manager;

    setUp(() {
      factory = FakeFactory();
      preferences = fakePreferences();
      manager = VideoPlayerControllerManager(
        factory: factory,
        preferences: preferences,
      );
    });

    tearDown(() async {
      if (!manager.isClosed) await manager.close();
    });

    test('immediate close prevents queued initialization', () async {
      final loading = manager.setHlsUri(uri);
      await manager.close();
      await loading;
      expect(factory.sessions, isEmpty);
    });

    test('close invalidates pending quality changes', () async {
      factory.delayOpen = true;
      final loading = manager.setHlsUri(uri);
      final session = await factory.opening.future;
      await session.started.future;
      factory.delayOpen = false;
      final change = manager.setHlsUri(Uri.parse('https://example.test/other'));
      await manager.close();
      session.ready.complete();
      await Future.wait([loading, change]);
      expect(factory.sessions, [session]);
      expect(session.playing, isFalse);
    });

    test(
      'close interrupts opening and disposes the pending controller',
      () async {
        factory.delayOpen = true;
        final loading = manager.setHlsUri(uri);
        final session = await factory.opening.future;
        await session.started.future;
        await manager.close();
        session.ready.complete();
        await loading;
        expect(session.disposals, 1);
        expect(session.playing, isFalse);
      },
    );

    test(
      'failed initialization disposes the controller and permits retry',
      () async {
        factory.failOpen = true;
        await manager.setHlsUri(uri);
        expect(manager.state.isError, isTrue);
        expect(factory.sessions.singleOrNull?.disposals, 1);
        factory.failOpen = false;
        await manager.setHlsUri(uri);
        expect(manager.state.isSuccess, isTrue);
      },
    );

    test(
      'switching streams keeps paused position and playback preferences',
      () async {
        await manager.setHlsUri(uri);
        final session = await factory.opening.future;
        await session.seekTo(const Duration(seconds: 17));
        await session.pause();
        preferences
          ..volume = 0.4
          ..speed = 1.5;
        await manager.setHlsUri(Uri.parse('https://example.test/full.m3u8'));
        final value = manager.state.maybeController?.value;
        expect(value?.position, const Duration(seconds: 17));
        expect(value?.isPlaying, isFalse);
        expect(value?.volume, 0.4);
        expect(value?.playbackSpeed, 1.5);
        expect(session.disposals, 1);
      },
    );

    test(
      'runtime errors release the active stream and preserve progress',
      () async {
        await manager.setHlsUri(uri);
        final session = await factory.opening.future;
        await session.seekTo(const Duration(seconds: 17));
        final failed = manager.stream.firstWhere((state) => state.isError);
        session
          ..hasError = true
          ..publish();
        await failed;
        await session.disposed.future;
        await manager.setHlsUri(uri);
        expect(
          manager.state.maybeController?.value.position,
          const Duration(seconds: 17),
        );
        expect(manager.state.maybeController?.value.isPlaying, isTrue);
      },
    );

    test('mute restores the last audible level', () async {
      final title = TitleEpisodeSM(
        episodeId: '1',
        repository: FakeRepository(release([])),
      );
      addTearDown(title.close);
      final controls = VideoPlayerControlWM(
        controllerSM: manager,
        titleEpisodeSM: title,
        fullScreenService: _FullScreen(),
        preferences: preferences,
      );
      await manager.setHlsUri(uri);
      await controls.setVolume(0.3);
      await controls.toggleMute();
      expect(manager.state.maybeController?.value.volume, 0);
      await controls.toggleMute();
      expect(manager.state.maybeController?.value.volume, 0.3);
    });
  });

  group('Episode playback', () {
    late FakeRepository repository;
    late FakeFactory factory;
    late FakeHistory history;
    late FakeNavigation navigation;
    late PlaybackPreferences preferences;
    late VideoPlayerControllerManager manager;
    late VideoPlayerInfoSM info;
    late TitleEpisodeSM title;
    late VideoQualitySM quality;
    late PlayerEpisodeInteractor interactor;

    setUp(() async {
      factory = FakeFactory();
      history = FakeHistory();
      preferences = fakePreferences();
      navigation = FakeNavigation();
      repository = FakeRepository(
        release([episode('1'), episode('2', ordinal: 1.5)]),
      );
      manager = VideoPlayerControllerManager(
        factory: factory,
        preferences: preferences,
      );
      info = VideoPlayerInfoSM(controllerReadable: manager);
      title = TitleEpisodeSM(episodeId: '1', repository: repository);
      quality = VideoQualitySM(repository: repository);
      interactor = PlayerEpisodeInteractor(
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
    });

    tearDown(() async {
      await interactor.dispose();
      await info.close();
      await manager.close();
      await title.close();
      await quality.close();
    });

    Future<FakeSession> start() async {
      final playing = info.stream.firstWhere((value) => value.isPlaying);
      await quality.read();
      await title.read();
      await playing;
      return factory.opening.future;
    }

    test('empty HLS list does not create a controller', () async {
      repository.data = release([
        episode('1', hls: const PlayerHls(fhd: null, hd: null, sd: null)),
      ]);
      final empty = manager.stream.firstWhere((state) => state.isEmpty);
      await quality.read();
      await title.read();
      await empty;
      expect(factory.sessions, isEmpty);
    });

    test('opens the selected episode at its saved position', () async {
      history.resume = const Duration(seconds: 7);
      final session = await start();
      expect(session.position, history.resume);
    });

    test(
      'quality switch continues playing without an intermediate empty state',
      () async {
        final session = await start();
        await session.seekTo(const Duration(seconds: 8));
        final events = <VideoPlayerControllerState>[];
        final subscription = manager.stream.listen(events.add);
        final ready = manager.stream.firstWhere((value) => value.isSuccess);
        try {
          await quality.selectQuality(VideoQuality.fhd);
          await ready;
          expect(events, [
            const VideoPlayerControllerState.progress(),
            manager.state,
          ]);
          expect(factory.urls.lastOrNull?.path, '/1080.m3u8');
          expect(manager.state.maybeController?.value.isPlaying, isTrue);
          expect(
            manager.state.maybeController?.value.position,
            const Duration(seconds: 8),
          );
        } finally {
          await subscription.cancel();
        }
      },
    );

    test('periodic and exit checkpoints avoid duplicate writes', () async {
      final session = await start();
      await session.seekTo(const Duration(seconds: 15));
      await history.checkpoint.future;
      final next = info.stream.firstWhere(
        (state) => state.position.inSeconds == 16,
      );
      await session.seekTo(const Duration(seconds: 16));
      await next;
      interactor
        ..saveProgress()
        ..saveProgress();
      expect(history.writes.map((write) => write.position.inSeconds), [15, 16]);
    });

    test('explicit quality selection is retained for later episodes', () async {
      await start();
      await quality.selectQuality(VideoQuality.auto);
      expect(repository.quality, VideoQuality.auto);
    });

    test('pause checkpoints short playback', () async {
      final session = await start();
      await session.seekTo(const Duration(seconds: 5));
      await session.pause();
      await history.checkpoint.future;
      expect(history.writes.singleOrNull, (
        position: const Duration(seconds: 5),
        completed: false,
      ));
    });

    test(
      'completion advances exactly once to the next listed episode',
      () async {
        final session = await start();
        session
          ..completed = true
          ..publish()
          ..publish();
        expect(await navigation.next.future, '2');
        await history.checkpoint.future;
        expect(history.writes.singleOrNull, (
          position: const Duration(minutes: 1),
          completed: true,
        ));
      },
    );

    test('last episode completion does not restart the release', () async {
      repository.data = release([episode('1')]);
      final session = await start();
      session
        ..completed = true
        ..publish();
      await history.checkpoint.future;
      expect(navigation.opened, isEmpty);
    });

    test('disabled auto-advance still saves completion', () async {
      preferences.settings.createOrUpdate(
        preferences.value.withOption(PlaybackOption.autoAdvance, false),
      );
      final session = await start();
      session
        ..completed = true
        ..publish();
      await history.checkpoint.future;
      expect(navigation.opened, isEmpty);
      expect(history.writes.singleOrNull?.completed, isTrue);
    });
  });
}
