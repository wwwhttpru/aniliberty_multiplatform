import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/video_player/widget/consumer/consumer.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/scope/scope.dart';
import 'package:material_ui/material_ui.dart';

class VideoProgressSlider extends StatefulWidget {
  const VideoProgressSlider({super.key});

  @override
  State<VideoProgressSlider> createState() => _VideoProgressSliderState();
}

class _VideoProgressSliderState extends State<VideoProgressSlider> {
  double? _dragPosition;

  @override
  Widget build(BuildContext context) => VideoPlayerInfoStateBuilder(
    buildWhen: (prev, next) =>
        prev.position != next.position || prev.duration != next.duration,
    builder: (context, state, _) => Slider(
      value: _dragPosition ?? _value(state.duration, state.position),
      onChanged: _onDrag,
      onChangeEnd: _seek,
      allowedInteraction: SliderInteraction.tapAndSlide,
    ),
  );

  double _value(Duration duration, Duration position) {
    final durationInMS = duration.inMilliseconds;
    final positionInMS = position.inMilliseconds;

    if (duration.inMilliseconds == 0) {
      return 0;
    }

    return (positionInMS / durationInMS).clamp(0.0, 1.0);
  }

  void _onDrag(double value) => setState(() => _dragPosition = value);

  void _seek(double value) {
    setState(() => _dragPosition = null);
    final scope = PlayerEpisodeScope.containerOf(context, listen: false);
    final state = scope.infoSM.state;
    if (!state.isInitialized) return;
    final target = state.duration * value;
    unawaited(scope.controlWM.seekTo(target));
  }
}
