import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/playback_preferences.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/consumer/consumer.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/scope/scope.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/utils/utils.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';
import 'package:yx_state_flutter/yx_state_flutter.dart';

/// Preserves the aspect ratio in both modes. Cover clips only the overflow.
class AdaptedVideoPlayer extends StatelessWidget {
  final VideoPlayerController controller;

  const AdaptedVideoPlayer({
    required this.controller,
    super.key,
  });

  @override
  Widget build(BuildContext context) => StateSelector(
    stateReadable: PlayerEpisodeScope.containerOf(context).preferences.settings,
    selector: (state) => state.value[PlaybackOption.fillScreen],
    builder: (context, fill, child) => VideoPlayerInfoStateSelector<double>(
      selector: (state) => VideoAspectRatioUtils.getSafeAspectRatio(
        state.aspectRatio,
      ),
      builder: (context, ratio, video) => FractionallySizedBox(
        widthFactor: 1,
        heightFactor: 1,
        child: FittedBox(
          fit: fill ? BoxFit.cover : BoxFit.contain,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(width: 720 * ratio, height: 720, child: video),
        ),
      ),
      child: child,
    ),
    child: VideoPlayer(controller),
  );
}
