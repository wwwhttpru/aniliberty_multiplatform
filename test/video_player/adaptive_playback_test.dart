import 'package:aniliberty_multiplatform/src/features/video_player/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/service/adaptive_playback.dart';
import 'package:flutter_test/flutter_test.dart';

import 'playback_fakes.dart';

const _hls = PlayerHls(
  sd: 'https://example.test/480.m3u8',
  hd: 'https://example.test/720.m3u8',
  fhd: 'https://example.test/1080.m3u8',
);

VideoPlayerState _sample(
  int seconds, {
  bool buffering = false,
  bool playing = true,
  int ahead = 35,
}) => VideoPlayerState(
  position: Duration(seconds: seconds),
  duration: const Duration(minutes: 24),
  bufferedAhead: Duration(seconds: ahead),
  volume: 1,
  playbackSpeed: 1,
  aspectRatio: 16 / 9,
  isInitialized: true,
  isPlaying: playing,
  isBuffering: buffering,
  isCompleted: false,
  hasError: false,
);

void main() {
  test('Auto is only available for distinct valid variants', () {
    const single = PlayerHls(
      fhd: null,
      hd: 'https://example.test/a',
      sd: 'https://example.test/a',
    );
    expect(VideoQuality.auto.hasQualityByHls(single), isFalse);
    expect(VideoQuality.auto.hasQualityByHls(_hls), isTrue);
    expect(VideoQuality.auto.resolve(_hls), VideoQuality.hd);
  });

  test(
    'only sustained buffering reduces quality and forbids bouncing back',
    () {
      final policy = AdaptiveQuality(_hls, VideoQuality.hd);
      for (var i = 0; i < 7; i++) {
        expect(policy.sample(_sample(0, buffering: true)), isFalse);
      }
      expect(policy.sample(_sample(0, buffering: true)), isTrue);
      expect(policy.current, VideoQuality.sd);
      for (var i = 0; i < 80; i++) {
        expect(policy.sample(_sample(i)), isFalse);
      }
      expect(policy.current, VideoQuality.sd);
    },
  );

  test('two slow stalls cause a downgrade, pause resets the count', () {
    final policy = AdaptiveQuality(_hls, VideoQuality.fhd);
    for (var i = 0; i < 3; i++) {
      expect(policy.sample(_sample(0, buffering: true)), isFalse);
    }
    policy.sample(_sample(0, playing: false));
    for (var i = 0; i < 3; i++) {
      expect(policy.sample(_sample(1, buffering: true)), isFalse);
    }
    policy.sample(_sample(2));
    for (var i = 0; i < 2; i++) {
      expect(policy.sample(_sample(2, buffering: true)), isFalse);
    }
    expect(policy.sample(_sample(2, buffering: true)), isTrue);
    expect(policy.current, VideoQuality.hd);
  });

  test(
    'upgrade needs a minute of steady playback and enough buffered data',
    () {
      final policy = AdaptiveQuality(_hls, VideoQuality.hd);
      for (var i = 0; i < 100; i++) {
        expect(policy.sample(_sample(i, ahead: 8)), isFalse);
      }
      for (var i = 100; i < 159; i++) {
        expect(policy.sample(_sample(i)), isFalse);
      }
      expect(policy.sample(_sample(159)), isTrue);
      expect(policy.current, VideoQuality.fhd);
      expect(policy.onFailure(), isTrue);
      expect(policy.current, VideoQuality.hd);
    },
  );

  test('automatic switch keeps progress and cancels polling on exit', () async {
    final factory = FakeFactory();
    final manager = VideoPlayerControllerManager(
      factory: factory,
      preferences: fakePreferences(),
    );
    final adaptive = AdaptivePlayback(manager);
    addTearDown(manager.close);
    try {
      await adaptive.start(_hls, VideoQuality.hd, const Duration(seconds: 12));
      final hd = await factory.opening.future;
      hd.buffering = true;
      for (var i = 0; i < 8; i++) {
        await adaptive.sample();
      }
      expect(factory.urls.map((uri) => uri.path), ['/720.m3u8', '/480.m3u8']);
      expect(hd.disposals, 1);
      expect(
        manager.state.maybeController?.value.position,
        const Duration(seconds: 12),
      );
      expect(manager.state.maybeController?.value.isPlaying, isTrue);
    } finally {
      adaptive.cancel();
    }
  });

  test('failed variants are attempted at most once', () async {
    final factory = FakeFactory()..failOpen = true;
    final manager = VideoPlayerControllerManager(
      factory: factory,
      preferences: fakePreferences(),
    );
    final adaptive = AdaptivePlayback(manager);
    addTearDown(manager.close);
    try {
      await adaptive.start(_hls, VideoQuality.hd, null);
      expect(factory.urls.map((uri) => uri.path), [
        '/720.m3u8',
        '/480.m3u8',
        '/1080.m3u8',
      ]);
      expect(manager.state.isError, isTrue);
    } finally {
      adaptive.cancel();
    }
  });
}
