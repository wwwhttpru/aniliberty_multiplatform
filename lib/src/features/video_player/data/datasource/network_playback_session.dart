import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/playback_session.dart';
import 'package:video_player/video_player.dart';

/// Uses the registered video_player backend for the current platform.
final class NetworkPlaybackFactory implements PlaybackSessionFactory {
  const NetworkPlaybackFactory();

  @override
  NetworkPlaybackSession create(Uri uri) => NetworkPlaybackSession(
    VideoPlayerController.networkUrl(
      uri,
      formatHint: VideoFormat.hls,
      videoPlayerOptions: VideoPlayerOptions(
        webOptions: const VideoPlayerWebOptions(
          allowContextMenu: false,
        ),
      ),
    ),
  );
}

/// Holds the native controller for rendering and maps changes to player state.
final class NetworkPlaybackSession implements PlaybackSession {
  final VideoPlayerController controller;
  final _changes = StreamController<VideoPlayerState>.broadcast();

  NetworkPlaybackSession(this.controller);

  @override
  Stream<VideoPlayerState> get changes => _changes.stream;

  @override
  VideoPlayerState get value {
    final current = controller.value;
    var bufferedAhead = Duration.zero;
    for (final range in current.buffered) {
      if (range.start <= current.position && current.position < range.end) {
        bufferedAhead = range.end - current.position;
        break;
      }
    }
    return VideoPlayerState(
      bufferedAhead: bufferedAhead,
      position: current.position,
      duration: current.duration,
      volume: current.volume,
      playbackSpeed: current.playbackSpeed,
      aspectRatio: current.aspectRatio,
      isInitialized: current.isInitialized,
      isPlaying: current.isPlaying,
      isBuffering: current.isBuffering,
      isCompleted: current.isCompleted,
      hasError: current.hasError,
    );
  }

  @override
  Future<void> init() async => controller.addListener(_onChanged);

  @override
  Future<void> open() => controller.initialize();

  void _onChanged() => _changes.add(value);

  @override
  Future<void> play() => controller.play();

  @override
  Future<void> pause() => controller.pause();

  @override
  Future<void> seekTo(Duration position) => controller.seekTo(position);

  @override
  Future<void> setPlaybackSpeed(double speed) =>
      controller.setPlaybackSpeed(speed);

  @override
  Future<void> setVolume(double volume) => controller.setVolume(volume);

  @override
  Future<void> dispose() async {
    controller.removeListener(_onChanged);
    await _changes.close();
    // Some plugins never finish creation after a platform exception.
    await controller.dispose().timeout(const Duration(seconds: 5));
  }
}
