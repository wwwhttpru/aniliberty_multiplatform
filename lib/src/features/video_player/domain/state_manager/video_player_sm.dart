import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/playback_session.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/state/video_player_controller_state.dart';
import 'package:yx_state/yx_state.dart';

/// Exposes only the active stream's playback state to the controls.
class VideoPlayerInfoSM extends StateManager<VideoPlayerState> {
  final StateReadable<VideoPlayerControllerState> _controllerReadable;
  StreamSubscription<VideoPlayerControllerState>? _onControllerSub;
  StreamSubscription<VideoPlayerState>? _onValueSub;

  VideoPlayerInfoSM({
    required this._controllerReadable,
  }) : super(const VideoPlayerState.uninitialized());

  Future<void> init() {
    _onControllerSub = _controllerReadable.stream.listen(_onController);
    return _onController(_controllerReadable.state);
  }

  Future<void> _onController(VideoPlayerControllerState value) => handle(
    (emit) async {
      await _onValueSub?.cancel();
      _onValueSub = null;
      final session = value.maybeController;
      if (session == null) {
        emit(const VideoPlayerState.uninitialized());
        return;
      }
      _onValueSub = session.changes.listen((next) => _onValue(session, next));
      emit(session.value);
    },
    identifier: 'changePlaybackSession',
  );

  Future<void> _onValue(PlaybackSession session, VideoPlayerState value) =>
      handle(
        (emit) async {
          if (identical(_controllerReadable.state.maybeController, session)) {
            emit(value);
          }
        },
        identifier: 'updatePlayback',
      );

  @override
  Future<void> close() async {
    await _onControllerSub?.cancel();
    _onControllerSub = null;
    await super.close();
    await _onValueSub?.cancel();
    _onValueSub = null;
  }
}
