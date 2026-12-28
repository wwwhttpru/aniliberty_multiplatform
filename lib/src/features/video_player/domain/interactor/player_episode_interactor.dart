import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/history/domain/playback_history.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/episode.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/playback_preferences.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/playback_session.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/video_quality.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/interactor/video_player_navigation_interactor.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/service/adaptive_playback.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/state_manager/title_episode_sm.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/state_manager/video_player_controller_manager.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/state_manager/video_player_sm.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/state_manager/video_quality_sm.dart';
import 'package:rxdart/rxdart.dart';

/// Coordinates the selected stream, progress and optional episode advance.
final class PlayerEpisodeInteractor {
  final TitleEpisodeSM _titleEpisodeSM;
  final VideoQualitySM _videoQualitySM;
  final VideoPlayerInfoSM _videoPlayerInfoSM;
  final VideoPlayerControllerManager _controllerManager;
  final IVideoPlayerNavigationInteractor _navigation;
  final IPlaybackHistory _history;
  final PlaybackPreferences _preferences;

  late final _adaptive = AdaptivePlayback(_controllerManager);
  int _selectionId = 0;
  StreamSubscription<void>? _selection;
  StreamSubscription<VideoPlayerState>? _playback;
  ({Duration position, bool completed})? _lastSaved;
  VideoPlayerState? _lastValue;
  bool _completed = false;
  bool _watched = false;

  PlayerEpisodeInteractor({
    required this._titleEpisodeSM,
    required this._videoQualitySM,
    required this._videoPlayerInfoSM,
    required this._controllerManager,
    required this._navigation,
    required this._history,
    required this._preferences,
  });

  Future<void> init() async {
    _playback = _videoPlayerInfoSM.stream.listen(_onPlayback);
    _selection = Rx.combineLatest2(
      _titleEpisodeSM.stream.startWith(_titleEpisodeSM.state),
      _videoQualitySM.stream.startWith(_videoQualitySM.state),
      (title, quality) => (title.episodeOrNull, quality.qualityOrNull),
    ).distinct().listen(_selectStream);
  }

  Future<void> _selectStream((Episode?, VideoQuality?) selection) async {
    final (episode, quality) = selection;
    final request = ++_selectionId;
    _adaptive.cancel();
    if (episode == null || quality == null) return;

    final resolved = quality.resolve(episode.hls);
    final uri = resolved?.streamUri(episode.hls);
    if (resolved == null || uri == null) {
      await _controllerManager.setEmpty();
      return;
    }

    Duration? resume;
    if (_lastValue == null) {
      try {
        resume = await _history
            .resumePosition(episode.uuid)
            .timeout(const Duration(seconds: 5));
      } on Exception catch (error, stackTrace) {
        if (request == _selectionId) {
          _controllerManager.reportHistoryError(error, stackTrace);
        }
      }
    }
    if (request != _selectionId) return;
    if (quality == VideoQuality.auto && quality.hasQualityByHls(episode.hls)) {
      await _adaptive.start(episode.hls, resolved, resume);
    } else {
      await _controllerManager.setHlsUri(uri, position: resume);
    }
  }

  void _onPlayback(VideoPlayerState value) {
    final hasTimeline = value.isInitialized && value.duration > Duration.zero;
    if (!hasTimeline || value.hasError) return;
    final paused = (_lastValue?.isPlaying ?? false) && !value.isPlaying;
    final finished = value.isCompleted && !_completed;
    // The site marks a viewing at 85%, independently of the media end event.
    // Seeking back during the same session must not clear that mark.
    final newlyWatched =
        !_watched &&
        (finished ||
            value.position.inMilliseconds * 100 >=
                value.duration.inMilliseconds * 85);
    if (newlyWatched) {
      _watched = true;
      _titleEpisodeSM.queuePlayback?.markWatched();
    }
    _lastValue = value;
    _completed = value.isCompleted;
    final distance = (value.position - (_lastSaved?.position ?? Duration.zero))
        .abs();
    if (paused ||
        finished ||
        newlyWatched ||
        distance >= const Duration(seconds: 15)) {
      unawaited(_checkpoint(value));
    }
    if (!finished) return;
    final autoAdvance = _preferences.value[PlaybackOption.autoAdvance];
    if (_titleEpisodeSM.queuePlayback case final playlist?) {
      playlist.finish(autoAdvance: autoAdvance);
    } else if (autoAdvance) {
      final next = _titleEpisodeSM.state.nextEpisode;
      if (next != null) _navigation.openVideoPlayer(next.uuid);
    }
  }

  /// Enqueues the final position before a route is removed. The shared history
  /// repository owns pending writes across episode transitions.
  void saveProgress() {
    final last = _lastValue;
    if (last != null) unawaited(_checkpoint(last));
  }

  Future<void> _checkpoint(VideoPlayerState value) async {
    final title = _titleEpisodeSM.state;
    final episode = title.episodeOrNull;
    final release = title.releaseOrNull;
    if (episode == null || release == null) return;
    final position = value.isCompleted ? value.duration : value.position;
    final checkpoint = (position: position, completed: _watched);
    if (position <= Duration.zero || checkpoint == _lastSaved) return;
    _lastSaved = checkpoint;
    try {
      await _history.record(
        episodeId: episode.uuid,
        releaseAlias: release.uuid,
        releaseName: release.name.ru,
        ordinal: episode.episode,
        position: position,
        duration: value.duration,
        completed: checkpoint.completed,
      );
    } on Exception catch (error, stackTrace) {
      if (_lastSaved == checkpoint) _lastSaved = null;
      _controllerManager.reportHistoryError(error, stackTrace);
    }
  }

  Future<void> dispose() async {
    _selectionId++;
    _adaptive.cancel();
    await _selection?.cancel();
    await _playback?.cancel();
    _selection = null;
    _playback = null;
  }
}
