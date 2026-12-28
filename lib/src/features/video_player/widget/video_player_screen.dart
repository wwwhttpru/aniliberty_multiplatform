import 'dart:async';

import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/queue/widget/queue_screen.dart';
import 'package:aniliberty_multiplatform/src/features/together/widget/party_scope.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/data/datasource/network_playback_session.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/component/component.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/component/playback_tools.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/consumer/consumer.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/episodes/episodes.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/scope/scope.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/settings/quality_selector.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/shortcuts/video_player_shortcuts.dart';
import 'package:material_ui/material_ui.dart';

/// Loads the selected episode when the route becomes visible.
class VideoPlayerScreen extends StatefulWidget {
  const VideoPlayerScreen({super.key});

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen>
    with WidgetsBindingObserver {
  bool _checkedFullscreen = false;

  void _onPlaybackReady(
    BuildContext context,
    VideoPlayerControllerState state,
  ) {
    if (_checkedFullscreen || !state.isSuccess) return;
    _checkedFullscreen = true;
    final scope = PlayerEpisodeScope.containerOf(context, listen: false);
    if (scope.preferences.value[PlaybackOption.autoFullscreen] &&
        !scope.fullScreenService.isFullscreen) {
      unawaited(scope.controlWM.toggleFullscreen());
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      PlayerEpisodeScope.containerOf(context, listen: false).saveProgress();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _load() {
    final scope = PlayerEpisodeScope.containerOf(context, listen: false);
    if (scope.videoQualitySM.state.isIdle ||
        scope.videoQualitySM.state.isError) {
      unawaited(scope.videoQualitySM.read());
    }
    unawaited(scope.titleEpisodeSM.read());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: VideoPlayerControllerListener(
      listener: _onPlaybackReady,
      child: TitleEpisodeStateBuilder(
        builder: (context, episode, _) => episode.map(
          idle: (_) => const _ProgressLayout(),
          progress: (_) => const _ProgressLayout(),
          error: (_) => _MessageLayout(
            stage: PlaybackStage.episode,
            message: 'Не удалось загрузить эпизод',
            showEpisodes:
                PlayerEpisodeScope.titleEpisodeSMOf(context).queuePlayback !=
                null,
            onRetry: _load,
          ),
          restricted: (value) => _MessageLayout(
            stage: switch (value.reason) {
              PlaybackRestriction.geography => PlaybackStage.geography,
              PlaybackRestriction.copyright => PlaybackStage.copyright,
            },
            showEpisodes:
                PlayerEpisodeScope.titleEpisodeSMOf(context).queuePlayback !=
                null,
            message: switch (value.reason) {
              PlaybackRestriction.geography =>
                'Эпизод недоступен в вашем регионе',
              PlaybackRestriction.copyright =>
                'Просмотр ограничен правообладателем',
            },
          ),
          success: (value) => _EpisodeLayout(
            episode: value.selectedEpisode,
            onRetry: _load,
          ),
        ),
      ),
    ),
    drawer: switch (PlayerEpisodeScope.titleEpisodeSMOf(context)
        .queuePlayback) {
      final playback? => QueueDrawer(playback: playback),
      null => const EpisodesDrawer(),
    },
    drawerEnableOpenDragGesture: false,
  );
}

class _EpisodeLayout extends StatelessWidget {
  final Episode episode;
  final VoidCallback onRetry;

  const _EpisodeLayout({required this.episode, required this.onRetry});

  @override
  Widget build(BuildContext context) => VideoQualityStateBuilder(
    builder: (context, quality, _) => quality.map(
      idle: (_) => const _ProgressLayout(),
      progress: (_) => const _ProgressLayout(),
      error: (_) => _MessageLayout(
        stage: PlaybackStage.settings,
        episode: episode,
        message: 'Не удалось загрузить настройки видео',
        onRetry: onRetry,
      ),
      success: (_) => VideoPlayerControllerBuilder(
        builder: (context, video, _) => video.map(
          progress: (_) => const _ProgressLayout(),
          empty: (_) => _MessageLayout(
            stage: PlaybackStage.noStream,
            episode: episode,
            quality: quality.qualityOrNull,
            message: 'У эпизода нет доступных видеопотоков',
            onRetry: onRetry,
            showEpisodes: true,
          ),
          error: (_) => _MessageLayout(
            stage: PlaybackStage.playbackError,
            episode: episode,
            quality: quality.qualityOrNull,
            message: 'Не удалось воспроизвести видео',
            onRetry: onRetry,
            showEpisodes: true,
          ),
          success: (value) {
            final session = value.controller;
            if (session is! NetworkPlaybackSession) {
              return _MessageLayout(
                stage: PlaybackStage.unavailable,
                episode: episode,
                quality: quality.qualityOrNull,
                message: 'Видеоплеер недоступен',
              );
            }
            return PartyPlayback(
              key: ObjectKey(session),
              episodeId: episode.uuid,
              player: session,
              child: PlayerControlOverlay(
                child: VideoPlayerShortcuts(
                  child: AdaptedVideoPlayer(controller: session.controller),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _ProgressLayout extends StatelessWidget {
  const _ProgressLayout();

  @override
  Widget build(BuildContext context) => SafeArea(
    minimum: context.spacingAll,
    child: const Stack(
      children: [
        Align(
          alignment: AlignmentDirectional.topStart,
          child: ExitButton(),
        ),
        Center(child: ProgressLayout()),
      ],
    ),
  );
}

class _MessageLayout extends StatelessWidget {
  final PlaybackStage stage;
  final String message;
  final VoidCallback? onRetry;
  final bool showEpisodes;
  final Episode? episode;
  final VideoQuality? quality;

  const _MessageLayout({
    required this.stage,
    required this.message,
    this.onRetry,
    this.showEpisodes = false,
    this.episode,
    this.quality,
  });

  @override
  Widget build(BuildContext context) => SafeArea(
    minimum: context.spacingAll,
    child: Column(
      children: [
        const Align(
          alignment: AlignmentDirectional.topStart,
          child: ExitButton(),
        ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              child: Column(
                spacing: 16,
                children: [
                  Text(message, textAlign: TextAlign.center),
                  if (stage == PlaybackStage.playbackError)
                    if (episode case final current?)
                      QualitySelector(hls: current.hls),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    children: [
                      if (onRetry != null)
                        FilledButton(
                          onPressed: onRetry,
                          child: const Text('Повторить'),
                        ),
                      if (showEpisodes)
                        TextButton(
                          onPressed: Scaffold.of(context).openDrawer,
                          child: const Text('Выбрать эпизод'),
                        ),
                    ],
                  ),
                  PlaybackTools(
                    stage: stage,
                    episode: episode,
                    quality: quality,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
