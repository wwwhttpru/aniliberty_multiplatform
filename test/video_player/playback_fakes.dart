import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/history/domain/playback_history.dart';
import 'package:aniliberty_multiplatform/src/features/settings/domain/state_manager/setting_value_sm.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

const sources = PlayerHls(
  fhd: 'https://example.test/1080.m3u8',
  hd: 'https://example.test/720.m3u8',
  sd: null,
);

Episode episode(String id, {PlayerHls hls = sources, double ordinal = 1}) =>
    Episode(
      name: 'Episode $id',
      episode: ordinal,
      uuid: id,
      hls: hls,
      opening: const Skips(startSec: 5, stopSec: 10),
      ending: const Skips(startSec: 50, stopSec: 60),
      preview: null,
    );

TitleRelease release(
  Iterable<Episode> episodes, {
  PlaybackRestriction? restriction,
}) => TitleRelease(
  uuid: 'release',
  name: const TitleName(ru: 'Релиз', en: null, alternative: null),
  episodes: List.unmodifiable(episodes),
  restriction: restriction,
);

class FakeRepository implements IVideoPlayerRepository {
  TitleRelease data;
  bool unavailable = false;
  VideoQuality quality = VideoQuality.hd;
  FakeRepository(this.data);

  @override
  Future<TitleRelease> loadReleaseForEpisode(String releaseEpisodeId) async {
    if (unavailable) throw const FormatException('Test failure');
    return data;
  }

  @override
  Future<VideoQuality> readVideoQuality() async => quality;

  @override
  void selectVideoQuality(VideoQuality quality) => this.quality = quality;
}

class FakeFactory implements PlaybackSessionFactory {
  final sessions = <FakeSession>[];
  final urls = <Uri>[];
  bool failOpen = false;
  bool delayOpen = false;
  final opening = Completer<FakeSession>();

  @override
  FakeSession create(Uri uri) {
    final session = FakeSession(failOpen: failOpen, delayOpen: delayOpen);
    sessions.add(session);
    urls.add(uri);
    if (!opening.isCompleted) opening.complete(session);
    return session;
  }
}

class FakeSession implements PlaybackSession {
  final bool failOpen;
  final bool delayOpen;
  final started = Completer<void>();
  final ready = Completer<void>();
  final disposed = Completer<void>();
  final _changes = StreamController<VideoPlayerState>.broadcast();
  int disposals = 0;
  bool initialized = false;
  bool playing = false;
  bool hasError = false;
  bool completed = false;
  bool buffering = false;
  Duration position = Duration.zero;
  double volume = 1;
  double speed = 1;

  FakeSession({required this.failOpen, required this.delayOpen});

  @override
  Stream<VideoPlayerState> get changes => _changes.stream;

  @override
  VideoPlayerState get value => VideoPlayerState(
    position: position,
    duration: const Duration(minutes: 1),
    volume: volume,
    playbackSpeed: speed,
    aspectRatio: 16 / 9,
    isInitialized: initialized,
    isPlaying: playing,
    isBuffering: buffering,
    isCompleted: completed,
    hasError: hasError,
  );

  @override
  Future<void> init() async {}

  @override
  Future<void> open() async {
    started.complete();
    if (failOpen) throw const FormatException('Test failure');
    if (delayOpen) await ready.future;
    initialized = true;
  }

  @override
  Future<void> play() async {
    playing = true;
    publish();
  }

  @override
  Future<void> pause() async {
    playing = false;
    publish();
  }

  @override
  Future<void> seekTo(Duration target) async {
    position = target;
    publish();
  }

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    this.speed = speed;
    publish();
  }

  @override
  Future<void> setVolume(double volume) async {
    this.volume = volume;
    publish();
  }

  void publish() => _changes.add(value);

  @override
  Future<void> dispose() async {
    disposals++;
    await _changes.close();
    disposed.complete();
  }
}

class FakeNavigation extends Fake implements IVideoPlayerNavigationInteractor {
  final opened = <String>[];
  final next = Completer<String>();
  @override
  void openVideoPlayer(String episodeId) {
    opened.add(episodeId);
    if (!next.isCompleted) next.complete(episodeId);
  }
}

class FakeHistory implements IPlaybackHistory {
  final writes = <({Duration position, bool completed})>[];
  final checkpoint = Completer<void>();
  Duration? resume;

  @override
  Future<Duration?> resumePosition(String episodeId) async => resume;

  @override
  Future<void> record({
    required String episodeId,
    required String releaseAlias,
    required String releaseName,
    required double ordinal,
    required Duration position,
    required Duration duration,
    required bool completed,
  }) async {
    writes.add((position: position, completed: completed));
    if (!checkpoint.isCompleted) checkpoint.complete();
  }
}

PlaybackPreferences fakePreferences() {
  final settings = PlaybackSettingsSM(useCase: _FakeSetting());
  addTearDown(settings.close);
  return PlaybackPreferences(settings);
}

class _FakeSetting implements ISettingValueUseCase<PlaybackOptions> {
  @override
  PlaybackOptions get defaultValue => const PlaybackOptions.defaults();

  @override
  Future<PlaybackOptions> read() async => defaultValue;

  @override
  Future<void> createOrUpdate(PlaybackOptions value) async {}
}
