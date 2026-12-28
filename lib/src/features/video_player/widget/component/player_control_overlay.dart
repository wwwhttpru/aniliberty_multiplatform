import 'dart:async';

import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/together/widget/party_screen.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/playback_preferences.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/playback_session.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/component/episode_name_tile.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/component/episodes_button.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/component/exit_button.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/component/full_screen_button.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/component/hide_control_overlay.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/component/next_episode_button.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/component/play_pause_button.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/component/seek_button.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/component/skip_button.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/component/title_name_tile.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/component/video_duration.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/component/video_progress_slider.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/consumer/consumer.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/scope/scope.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/settings/settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_state_flutter/yx_state_flutter.dart';

class PlayerControlOverlay extends StatelessWidget {
  final Widget child;

  const PlayerControlOverlay({
    required this.child,
    super.key,
  });

  @override
  Widget build(BuildContext context) => StateSelector(
    stateReadable: PlayerEpisodeScope.containerOf(context).preferences.settings,
    selector: (state) => state.value[PlaybackOption.tvMode],
    builder: (context, tvMode, _) => _buildOverlay(context, tvMode: tvMode),
  );

  Widget _buildOverlay(BuildContext context, {required bool tvMode}) {
    final overlay = HideControlOverlay(
      tvMode: tvMode,
      child: ExcludeFocus(excluding: tvMode, child: child),
      additionalControls: [
        Positioned(
          left: context.spacingHOrSa.left,
          child: const Wrap(
            alignment: WrapAlignment.end,
            spacing: 4,
            children: [
              SkipButton(),
              NextEpisodeButton(),
            ],
          ),
          right: _safeRightPadding(context),
          // Leave room for the bottom controls, timeline and episode title.
          bottom: 160 + _safeBottomPadding(context),
        ),
        const _ProgressIndicator(),
      ],
      controls: SafeArea(
        minimum: context.spacingAll,
        child: Stack(
          children: [
            const _CloseButton(),
            _BottomLayout(tvMode: tvMode),
            _ProgressSlider(tvMode: tvMode),
          ],
        ),
      ),
    );
    if (!tvMode) return overlay;
    return FocusTraversalGroup(
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: IconButton.styleFrom(
            minimumSize: const Size.square(64),
            iconSize: 36,
            focusColor: Theme.of(context).colorScheme.primaryContainer,
          ),
        ),
        child: overlay,
      ),
    );
  }

  /// Calculate the safe right padding by taking
  /// into account the safe area and the resolver padding.
  double _safeRightPadding(BuildContext context) {
    final padding = context.spacingHOrSa;
    return padding.right;
  }

  /// Calculate the safe bottom padding by taking
  /// into account the safe area and the resolver padding.
  double _safeBottomPadding(BuildContext context) {
    final padding = context.spacingVOrSa;
    return padding.bottom;
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton();

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.topStart,
    child: Row(
      children: [
        const ExitButton(),
        Expanded(
          child: TitleEpisodeStateSelector(
            selector: (value) => value.releaseOrNull?.name,
            builder: (context, state, _) {
              if (state == null) {
                return const SizedBox.shrink();
              }

              return TitleNameTile(name: state);
            },
          ),
        ),
        TitleEpisodeStateSelector(
          selector: (state) => state.episodeOrNull?.uuid,
          builder: (_, id, _) =>
              id == null ? const SizedBox.shrink() : PartyButton(episodeId: id),
        ),
      ],
    ),
  );
}

class _ProgressIndicator extends StatelessWidget {
  const _ProgressIndicator();

  @override
  Widget build(BuildContext context) => Center(
    child: VideoPlayerInfoStateSelector<bool>(
      selector: (state) => state.isBuffering,
      builder: (context, isBuffering, _) => isBuffering
          ? const CircularProgressIndicator()
          : const SizedBox.shrink(),
    ),
  );
}

class _PlayPauseButton extends StatelessWidget {
  final bool tvMode;
  const _PlayPauseButton({required this.tvMode});

  @override
  Widget build(BuildContext context) => VideoPlayerInfoStateBuilder(
    buildWhen: (prev, next) =>
        prev.isPlaying != next.isPlaying ||
        prev.isBuffering != next.isBuffering,
    builder: (context, state, _) => PlayPauseButton(
      tvMode: tvMode,
      onTap: () => _onTap(context),
      state: _onState(state),
    ),
  );

  void _onTap(BuildContext context) {
    final control = PlayerEpisodeScope.controlWMOf(
      context,
      listen: false,
    );

    unawaited(control.playOrPause());
  }

  PlayPauseButtonState _onState(VideoPlayerState state) {
    if (state.isBuffering) {
      return PlayPauseButtonState.progress;
    }

    return state.isPlaying
        ? PlayPauseButtonState.pause
        : PlayPauseButtonState.play;
  }
}

class _SeekNext extends StatelessWidget {
  const _SeekNext();

  @override
  Widget build(BuildContext context) => VideoPlayerInfoStateSelector(
    selector: (state) => state.isBuffering,
    builder: (context, isProgress, _) => SeekButton(
      onTap: () => _onTap(context),
      isProgress: isProgress,
      direction: SeekButtonDirection.next,
    ),
  );

  void _onTap(BuildContext context) {
    final control = PlayerEpisodeScope.controlWMOf(
      context,
      listen: false,
    );
    unawaited(control.seekNext());
  }
}

class _SeekPrev extends StatelessWidget {
  const _SeekPrev();

  @override
  Widget build(BuildContext context) => VideoPlayerInfoStateSelector(
    selector: (state) => state.isBuffering,
    builder: (context, isProgress, _) => SeekButton(
      onTap: () => _onTap(context),
      isProgress: isProgress,
      direction: SeekButtonDirection.prev,
    ),
  );

  void _onTap(BuildContext context) {
    final control = PlayerEpisodeScope.controlWMOf(
      context,
      listen: false,
    );
    unawaited(control.seekPrev());
  }
}

class _BottomLayout extends StatelessWidget {
  final bool tvMode;
  const _BottomLayout({required this.tvMode});

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.bottomCenter,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const EpisodesButton(),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _SeekPrev(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: _PlayPauseButton(tvMode: tvMode),
                ),
                const _SeekNext(),
              ],
            ),
          ),
        ),
        const SettingsButton(),
        const FullScreenButton(),
      ],
    ),
  );
}

class _EpisodeName extends StatelessWidget {
  const _EpisodeName();

  @override
  Widget build(BuildContext context) => TitleEpisodeStateSelector(
    selector: (state) => state.episodeOrNull,
    builder: (context, state, _) {
      if (state == null) {
        return const SizedBox.shrink();
      }

      return EpisodeNameTile(episode: state);
    },
  );
}

class _VideoPosition extends StatelessWidget {
  const _VideoPosition();

  @override
  Widget build(BuildContext context) => VideoPlayerInfoStateBuilder(
    buildWhen: (prev, next) => prev.position != next.position,
    builder: (context, state, _) => VideoDuration(duration: state.position),
  );
}

class _VideoDuration extends StatelessWidget {
  const _VideoDuration();

  @override
  Widget build(BuildContext context) => VideoPlayerInfoStateBuilder(
    buildWhen: (prev, next) => prev.duration != next.duration,
    builder: (context, state, _) => VideoDuration(duration: state.duration),
  );
}

class _ProgressSlider extends StatelessWidget {
  final bool tvMode;
  const _ProgressSlider({required this.tvMode});

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    bottom: tvMode ? 68 : 48,
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        _EpisodeName(),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _VideoPosition(),
            Expanded(child: VideoProgressSlider()),
            _VideoDuration(),
          ],
        ),
      ],
    ),
  );
}
