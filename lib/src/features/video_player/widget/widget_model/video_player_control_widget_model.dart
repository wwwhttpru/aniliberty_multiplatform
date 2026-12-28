import 'package:aniliberty_multiplatform/src/features/video_player/domain/domain.dart';

/// Actions shared by touch controls, settings and keyboard shortcuts.
abstract interface class IVideoPlayerControlWM {
  Future<void> play();
  Future<void> pause();
  Future<void> playOrPause();
  Future<void> seekNext();
  Future<void> seekPrev();
  Future<void> seekTo(Duration value);
  Future<void> skipOpening();
  Future<void> skipEnding();
  Future<void> toggleFullscreen();
  Future<void> setVolume(double volume);
  Future<void> toggleMute();
  Future<void> adjustVolume(double delta);
  Future<void> adjustSpeed({required bool increase});
  Future<void> boostWhile(Future<void> held);
  Future<void> setPlaybackSpeed(double speed);
}

final class VideoPlayerControlWM implements IVideoPlayerControlWM {
  final VideoPlayerControllerManager _controllerSM;
  final TitleEpisodeSM _titleEpisodeSM;
  final IFullScreenService _fullScreenService;
  final PlaybackPreferences _preferences;

  VideoPlayerControlWM({
    required this._controllerSM,
    required this._titleEpisodeSM,
    required this._fullScreenService,
    required this._preferences,
  });

  @override
  Future<void> pause() => _run((session) => session.pause());

  @override
  Future<void> play() => _run((session) => session.play());

  @override
  Future<void> playOrPause() {
    if (_controllerSM.state.maybeController?.value.isPlaying ?? false) {
      return pause();
    }
    return play();
  }

  @override
  Future<void> seekNext() => _seekBy(const Duration(seconds: 10));

  @override
  Future<void> seekPrev() => _seekBy(const Duration(seconds: -10));

  Future<void> _seekBy(Duration delta) async {
    final session = _controllerSM.state.maybeController;
    if (session != null) await seekTo(session.value.position + delta);
  }

  @override
  Future<void> seekTo(Duration value) => _run((session) {
    final end = session.value.duration;
    if (value.isNegative) return session.seekTo(Duration.zero);
    return session.seekTo(value > end ? end : value);
  });

  @override
  Future<void> skipOpening() =>
      _skip(_titleEpisodeSM.state.episodeOrNull?.opening);

  @override
  Future<void> skipEnding() =>
      _skip(_titleEpisodeSM.state.episodeOrNull?.ending);

  Future<void> _skip(Skips? timing) async {
    if (timing != null) await seekTo(Duration(seconds: timing.stopSec));
  }

  @override
  Future<void> toggleFullscreen() async {
    if (!_fullScreenService.isFullscreenSupported) return;
    try {
      await _fullScreenService.toggleFullscreen();
    } on Object catch (error, stackTrace) {
      _controllerSM.reportControlError(error, stackTrace);
    }
  }

  @override
  Future<void> setVolume(double volume) => _run((session) async {
    final level = volume.clamp(0.0, 1.0);
    await session.setVolume(level);
    _preferences.volume = level;
    if (level > 0) _preferences.audibleVolume = level;
  });

  @override
  Future<void> toggleMute() => setVolume(
    _preferences.volume == 0 ? _preferences.audibleVolume : 0,
  );

  @override
  Future<void> adjustVolume(double delta) =>
      setVolume(_preferences.volume + delta);

  @override
  Future<void> adjustSpeed({required bool increase}) async {
    final speed = _controllerSM.state.maybeController?.value.playbackSpeed;
    if (speed == null) return;
    const speeds = PlaybackOptions.speeds;
    final next = increase
        ? speeds.where((value) => value > speed).firstOrNull
        : speeds.where((value) => value < speed).lastOrNull;
    if (next != null) await setPlaybackSpeed(next);
  }

  /// Never persist the temporary rate or restore it on a replacement stream.
  @override
  Future<void> boostWhile(Future<void> held) async {
    final player = _controllerSM.state.maybeController;
    if (player == null || !player.value.isPlaying) return;
    final previous = player.value.playbackSpeed;
    if (previous == 2) return;
    try {
      await player.setPlaybackSpeed(2);
      await held;
      if (!_controllerSM.isClosed &&
          identical(_controllerSM.state.maybeController, player) &&
          player.value.playbackSpeed == 2) {
        await player.setPlaybackSpeed(previous);
      }
    } on Exception catch (error, stackTrace) {
      if (!_controllerSM.isClosed) {
        _controllerSM.reportControlError(error, stackTrace);
      }
    }
  }

  @override
  Future<void> setPlaybackSpeed(double speed) => _run((session) async {
    await session.setPlaybackSpeed(speed);
    _preferences.speed = speed;
  });

  Future<void> _run(Future<void> Function(PlaybackSession) action) async {
    final session = _controllerSM.state.maybeController;
    if (session == null) return;
    try {
      await action(session);
    } on Exception catch (error, stackTrace) {
      _controllerSM.reportControlError(error, stackTrace);
      if (!_controllerSM.isClosed) await _controllerSM.fail(session);
    }
  }
}
