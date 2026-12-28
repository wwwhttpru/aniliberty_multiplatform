import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/playback_preferences.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/playback_session.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/state/video_player_controller_state.dart';
import 'package:yx_state/yx_state.dart';

/// Owns the active session including the period before it is initialized.
/// One manager lives for one episode, so a retry can reuse its last position.
class VideoPlayerControllerManager
    extends StateManager<VideoPlayerControllerState> {
  final PlaybackSessionFactory _factory;
  final PlaybackPreferences _preferences;
  PlaybackSession? _session;
  StreamSubscription<VideoPlayerState>? _subscription;
  VideoPlayerState? _lastPlayback;
  Completer<void>? _cancelLoad;
  bool _closing = false;

  VideoPlayerControllerManager({
    required this._factory,
    required this._preferences,
  }) : super(const VideoPlayerControllerState.progress());

  /// Restores playback when replacing a stream, including after a failure.
  Future<void> setHlsUri(Uri uri, {Duration? position}) => handle(
    (emit) async {
      if (_closing || emit.isDone || isClosed) return;
      final previous = _session?.value;
      if (previous != null && previous.isInitialized && !previous.hasError) {
        _lastPlayback = previous;
      }
      emit(const VideoPlayerControllerState.progress());
      await _release();
      if (_closing || emit.isDone || isClosed) return;
      try {
        final next = _factory.create(uri);
        _session = next;
        final cancellation = _cancelLoad = Completer<void>();
        try {
          await Future.any([
            _open(next, position),
            cancellation.future,
          ]).timeout(const Duration(seconds: 30));
        } finally {
          _cancelLoad = null;
        }
        if (cancellation.isCompleted || emit.isDone) return;
        if (next.value.hasError || !next.value.isInitialized) {
          throw StateError('Playback initialization failed');
        }
        _subscription = next.changes.listen((value) => _onChange(next, value));
        _lastPlayback = next.value;
        emit(VideoPlayerControllerState.success(controller: next));
      } on Object catch (error, stackTrace) {
        await _release();
        if (!_closing && !emit.isDone && !isClosed) {
          emit(const VideoPlayerControllerState.error());
          addError(error, stackTrace, 'initializePlayback');
        }
      }
    },
    identifier: 'setUri',
  );

  Future<void> _open(PlaybackSession next, Duration? resume) async {
    await next.init();
    if (_closing || !identical(next, _session)) return;
    await next.open();
    if (_closing || !identical(next, _session)) return;
    final prior = _lastPlayback;
    final position = prior?.position ?? resume;
    if (position != null &&
        position > Duration.zero &&
        position < next.value.duration) {
      await next.seekTo(position);
    }
    if (_closing || !identical(next, _session)) return;
    if (_preferences.volume != next.value.volume) {
      await next.setVolume(_preferences.volume);
    }
    if (_closing || !identical(next, _session)) return;
    if (_preferences.speed != next.value.playbackSpeed) {
      await next.setPlaybackSpeed(_preferences.speed);
    }
    if (_closing || !identical(next, _session) || prior?.isPlaying == false) {
      return;
    }
    try {
      await next.play();
    } on Exception catch (error, stackTrace) {
      // Browsers may require a new user gesture for unmuted playback.
      addError(error, stackTrace, 'startPlayback');
      if (identical(next, _session)) await next.pause();
    }
  }

  void _onChange(PlaybackSession source, VideoPlayerState value) {
    if (_closing || !identical(source, _session)) return;
    if (value.hasError) {
      unawaited(fail(source));
      return;
    }
    if (value.isInitialized) _lastPlayback = value;
  }

  /// Records a command failure without logging the stream URL.
  void reportControlError(Object error, StackTrace stackTrace) =>
      addError(error, stackTrace, 'playbackControl');

  /// Progress failures are non-fatal and must not interrupt playback.
  void reportHistoryError(Object error, StackTrace stackTrace) =>
      addError(error, stackTrace, 'playbackHistory');

  /// A delayed failure must never tear down a newer quality selection.
  Future<void> fail(PlaybackSession source) => handle(
    (emit) async {
      if (_closing || !identical(source, _session)) return;
      emit(const VideoPlayerControllerState.error());
      await _release();
    },
    identifier: 'playbackFailure',
  );

  /// Disposes the stream when the API provides no playable variants.
  Future<void> setEmpty() => handle(
    (emit) async {
      if (_closing || emit.isDone || isClosed) return;
      emit(const VideoPlayerControllerState.empty());
      await _release();
    },
    identifier: 'setEmpty',
  );

  Future<void> _release() async {
    final session = _session;
    _session = null;
    try {
      await _subscription?.cancel();
      _subscription = null;
    } finally {
      try {
        await session?.dispose();
      } on Object catch (error, stackTrace) {
        addError(error, stackTrace, 'disposePlayback');
      }
    }
  }

  @override
  Future<void> close() async {
    _closing = true;
    final cancellation = _cancelLoad;
    if (cancellation != null && !cancellation.isCompleted) {
      cancellation.complete();
    }
    try {
      await super.close();
    } finally {
      await _release();
    }
  }
}
