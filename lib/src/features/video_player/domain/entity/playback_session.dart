/// Creates a separate session for each stream. The caller owns its disposal.
abstract interface class PlaybackSessionFactory {
  PlaybackSession create(Uri uri);
}

/// One HLS stream. Its current value is readable even before any changes.
abstract interface class PlaybackSession {
  VideoPlayerState get value;

  Stream<VideoPlayerState> get changes;

  Future<void> init();
  Future<void> open();
  Future<void> play();
  Future<void> pause();
  Future<void> seekTo(Duration position);
  Future<void> setPlaybackSpeed(double speed);
  Future<void> setVolume(double volume);
  Future<void> dispose();
}

/// Snapshot used by controls, progress tracking and quality changes.
final class VideoPlayerState {
  final Duration position;
  final Duration duration;
  final Duration bufferedAhead;
  final double volume;
  final double playbackSpeed;
  final double aspectRatio;
  final bool isInitialized;
  final bool isPlaying;
  final bool isBuffering;
  final bool isCompleted;
  final bool hasError;

  const VideoPlayerState({
    required this.position,
    required this.duration,
    required this.volume,
    required this.playbackSpeed,
    required this.aspectRatio,
    required this.isInitialized,
    required this.isPlaying,
    required this.isBuffering,
    required this.isCompleted,
    required this.hasError,
    this.bufferedAhead = Duration.zero,
  });

  const VideoPlayerState.uninitialized()
    : this(
        position: Duration.zero,
        duration: Duration.zero,
        volume: 1,
        playbackSpeed: 1,
        aspectRatio: 16 / 9,
        isInitialized: false,
        isPlaying: false,
        isBuffering: false,
        isCompleted: false,
        hasError: false,
      );
}
