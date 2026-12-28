import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/video_content/domain/domain.dart';
import 'package:meta/meta.dart';

/// {@template video_content_all_wm}
/// Widget model for video content all screen.
/// {@endtemplate}
abstract interface class IVideoContentAllWM {
  /// Closes the video content all screen
  void close();

  /// Opens a linked archive page or reuses its cached window.
  void read({int firstPage = 1});

  /// Loads or retries the next page.
  void loadMore({bool previous = false});
}

/// {@macro video_content_all_wm}
@immutable
class VideoContentAllWM implements IVideoContentAllWM {
  /// {@macro video_content_sm}
  final VideoContentSM _videoContentAllSM;

  /// {@macro video_content_navigation_interactor}
  final IVideoContentNavigationInteractor _navigationInteractor;

  /// {@macro video_content_all_wm}
  const VideoContentAllWM({
    required this._videoContentAllSM,
    required this._navigationInteractor,
  });

  @override
  void close() => _navigationInteractor.closeVideoContentAll();

  @override
  void read({int firstPage = 1}) =>
      unawaited(_videoContentAllSM.openAt(firstPage));

  @override
  void loadMore({bool previous = false}) =>
      unawaited(_videoContentAllSM.read(previous: previous));
}
