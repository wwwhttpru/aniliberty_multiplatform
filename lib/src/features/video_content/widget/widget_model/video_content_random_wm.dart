import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/video_content/domain/domain.dart';
import 'package:meta/meta.dart';

/// {@template video_content_random_wm}
/// Widget model for video content random screen.
/// {@endtemplate}
abstract interface class IVideoContentRandomWM {
  /// Loads random video content with a limit
  void read();

  /// Opens the video content all screen
  void openAll();
}

/// {@macro video_content_random_wm}
@immutable
class VideoContentRandomWM implements IVideoContentRandomWM {
  /// {@macro video_content_sm}
  final VideoContentSM _videoContentRandomSM;

  /// {@macro video_content_navigation_interactor}
  final IVideoContentNavigationInteractor _navigationInteractor;

  /// {@macro video_content_random_wm}
  const VideoContentRandomWM({
    required this._videoContentRandomSM,
    required this._navigationInteractor,
  });

  @override
  void read() {
    final state = _videoContentRandomSM.state;
    if (state.isProgress || state.isSuccess) {
      return;
    }

    unawaited(_videoContentRandomSM.read());
  }

  @override
  void openAll() => _navigationInteractor.openVideoContentAll();
}
