import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/video_player/domain/service/full_screen/managed_full_screen_service.dart';
import 'package:flutter/foundation.dart';
import 'package:window_manager/window_manager.dart';

/// Tracks native fullscreen changes, including those made outside the player.
final class DesktopFullScreenService extends ManagedFullScreenService
    with WindowListener {
  final WindowManager _window;
  final _changes = StreamController<bool>.broadcast();
  bool? _fullscreen;

  DesktopFullScreenService(this._window);

  @override
  bool get isFullscreen => _fullscreen ?? false;

  @override
  bool get isFullscreenSupported => _fullscreen != null;

  @override
  Stream<bool> get fullscreenStream => _changes.stream.distinct();

  @override
  Stream<bool> get fullscreenSupportedStream => const Stream.empty();

  @override
  Future<void> init() async {
    try {
      _fullscreen = await _window.isFullScreen();
      _window.addListener(this);
    } on Exception catch (error, stackTrace) {
      // A missing window plugin should only disable the fullscreen button.
      _fullscreen = null;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'desktop fullscreen',
        ),
      );
    }
  }

  @override
  void onWindowEnterFullScreen() => _update(fullscreen: true);

  @override
  void onWindowLeaveFullScreen() {
    onExternalExit();
    _update(fullscreen: false);
  }

  void _update({required bool fullscreen}) {
    if (_changes.isClosed || _fullscreen == fullscreen) return;
    _fullscreen = fullscreen;
    _changes.add(fullscreen);
  }

  @override
  Future<void> enterPlatformFullscreen() async {
    await _window.setFullScreen(true);
    _update(fullscreen: true);
  }

  @override
  Future<void> exitPlatformFullscreen() async {
    await _window.setFullScreen(false);
    onWindowLeaveFullScreen();
  }

  @override
  Future<void> disposePlatform() async {
    if (isFullscreenSupported) _window.removeListener(this);
    await _changes.close();
  }
}
