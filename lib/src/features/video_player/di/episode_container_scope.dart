import 'package:aniliberty_multiplatform/src/features/history/domain/playback_history.dart';
import 'package:aniliberty_multiplatform/src/features/queue/domain/queue_playback.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/data/datasource/network_playback_session.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/widget.dart';
import 'package:meta/meta.dart';
import 'package:yx_scope/yx_scope.dart';

abstract interface class EpisodeContainerOutputScope {
  ///
  /// * Domain *
  ///

  void saveProgress();

  abstract final PlaybackSkip playbackSkip;
  abstract final PlaybackPreferences preferences;
  abstract final TitleEpisodeSM titleEpisodeSM;
  abstract final VideoPlayerControllerManager controllerSM;
  abstract final VideoPlayerInfoSM infoSM;
  abstract final VideoQualitySM videoQualitySM;
  abstract final IFullScreenService fullScreenService;

  ///
  /// * Widget *
  ///

  abstract final IVideoPlayerControlWM controlWM;
  abstract final IEpisodesWM episodesWM;
  abstract final ISettingsWM settingsWM;
  abstract final IVideoShortcuts shortcuts;
}

abstract interface class EpisodeContainerInputFactory {
  /// Create input scope for Episode Container
  ///
  /// [episodeId] - ID of the episode
  EpisodeContainerInputScope create(String episodeId, {required bool queued});
}

@immutable
class EpisodeContainerInputScope {
  final IPlaybackHistory history;
  final QueuePlayback? queuePlayback;
  final PlaybackPreferences preferences;

  /// Shared across transitions between episodes.
  final IFullScreenService fullScreenService;

  /// Video player repository
  final IVideoPlayerRepository repository;

  /// Navigation interactor
  final IVideoPlayerNavigationInteractor navigationInteractor;

  /// Episode identifier
  final String episodeId;

  const EpisodeContainerInputScope({
    required this.fullScreenService,
    required this.history,
    required this.preferences,
    required this.repository,
    required this.navigationInteractor,
    required this.episodeId,
    this.queuePlayback,
  });

  @override
  int get hashCode => episodeId.hashCode;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is EpisodeContainerInputScope && episodeId == other.episodeId;
  }
}

class EpisodeContainerScope
    extends DataScopeContainer<EpisodeContainerInputScope>
    implements EpisodeContainerOutputScope {
  @override
  void saveProgress() => _episodeInteractor.get.saveProgress();

  @override
  PlaybackSkip get playbackSkip => _playbackSkip.get;

  @override
  PlaybackPreferences get preferences => data.preferences;

  @override
  TitleEpisodeSM get titleEpisodeSM => _titleEpisodeSM.get;

  @override
  VideoPlayerControllerManager get controllerSM => _controllerSM.get;

  @override
  VideoPlayerInfoSM get infoSM => _infoSM.get;

  @override
  VideoQualitySM get videoQualitySM => _videoQualitySM.get;

  @override
  IVideoPlayerControlWM get controlWM => _controlWM.get;

  @override
  IEpisodesWM get episodesWM => _episodesWM.get;

  @override
  ISettingsWM get settingsWM => _settingsWM.get;

  @override
  IVideoShortcuts get shortcuts => _shortcuts.get;

  @override
  IFullScreenService get fullScreenService => data.fullScreenService;

  @override
  List<Set<AsyncDep<Object?>>> get initializeQueue => [
    {_titleEpisodeSM, _videoQualitySM, _controllerSM},
    {_infoSM},
    {_episodeInteractor, _settingsWM, _shortcuts, _playbackSkip},
  ];

  EpisodeContainerScope({required super.data});

  late final _playbackSkip = rawAsyncDep(
    () => PlaybackSkip(
      info: _infoSM.get,
      title: _titleEpisodeSM.get,
      preferences: data.preferences,
      seek: _controlWM.get.seekTo,
    ),
    init: (value) => value.init(),
    dispose: (value) => value.dispose(),
  );

  late final _episodeInteractor = rawAsyncDep<PlayerEpisodeInteractor>(
    () => PlayerEpisodeInteractor(
      titleEpisodeSM: _titleEpisodeSM.get,
      videoQualitySM: _videoQualitySM.get,
      videoPlayerInfoSM: _infoSM.get,
      controllerManager: _controllerSM.get,
      navigation: data.navigationInteractor,
      history: data.history,
      preferences: data.preferences,
    ),
    init: (value) => value.init(),
    dispose: (value) => value.dispose(),
  );

  late final _titleEpisodeSM = rawAsyncDep(
    () => TitleEpisodeSM(
      episodeId: data.episodeId,
      queuePlayback: data.queuePlayback,
      repository: data.repository,
    ),
    init: (_) => Future<void>.value(),
    dispose: (value) => value.close(),
  );

  late final _controllerSM = rawAsyncDep<VideoPlayerControllerManager>(
    () => VideoPlayerControllerManager(
      factory: const NetworkPlaybackFactory(),
      preferences: data.preferences,
    ),
    init: (value) => Future<void>.value(),
    dispose: (value) => value.close(),
  );

  late final _infoSM = rawAsyncDep(
    () => VideoPlayerInfoSM(
      controllerReadable: _controllerSM.get,
    ),
    init: (value) => value.init(),
    dispose: (value) => value.close(),
  );

  late final _videoQualitySM = rawAsyncDep(
    () => VideoQualitySM(repository: data.repository),
    init: (_) => Future<void>.value(),
    dispose: (value) => value.close(),
  );

  late final _controlWM = dep(
    () => VideoPlayerControlWM(
      controllerSM: _controllerSM.get,
      titleEpisodeSM: _titleEpisodeSM.get,
      fullScreenService: data.fullScreenService,
      preferences: data.preferences,
    ),
  );

  late final _episodesWM = dep(
    () => EpisodesWM(
      episodeSM: _titleEpisodeSM.get,
      navigationInteractor: data.navigationInteractor,
    ),
  );

  late final _settingsWM = rawAsyncDep(
    () => SettingsWM(
      videoQualitySM: _videoQualitySM.get,
      titleEpisodeSM: _titleEpisodeSM.get,
      navigationInteractor: data.navigationInteractor,
    ),
    init: (value) => value.init(),
    dispose: (value) => value.dispose(),
  );

  late final _shortcuts = rawAsyncDep(
    () => VideoShortcuts(controlWM: _controlWM.get),
    init: (value) => value.init(),
    dispose: (value) => value.dispose(),
  );
}

class EpisodeContainerHolder
    extends
        BaseDataScopeHolder<
          EpisodeContainerOutputScope,
          EpisodeContainerScope,
          EpisodeContainerInputScope
        > {
  @override
  EpisodeContainerScope createContainer(
    EpisodeContainerInputScope data,
  ) => EpisodeContainerScope(data: data);
}
