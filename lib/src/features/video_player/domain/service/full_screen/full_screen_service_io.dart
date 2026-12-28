import 'dart:async';
import 'dart:io';

import 'package:aniliberty_multiplatform/src/features/video_player/data/datasource/desktop_full_screen_service.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/service/full_screen/i_full_screen_service.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/service/full_screen/managed_full_screen_service.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

/// Selects native window management on desktop and SystemChrome on mobile.
IFullScreenService createFullScreenService() {
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    return DesktopFullScreenService(windowManager);
  }
  return FullScreenServiceIO();
}

/// Restores the device orientation when the viewer leaves fullscreen.
final class FullScreenServiceIO extends ManagedFullScreenService {
  final _fullscreenController = StreamController<bool>.broadcast();
  final _fullscreenSupportedController = StreamController<bool>.broadcast();
  bool _isFullscreen = false;

  @override
  Stream<bool> get fullscreenStream => _fullscreenController.stream;

  @override
  Stream<bool> get fullscreenSupportedStream =>
      _fullscreenSupportedController.stream;

  @override
  bool get isFullscreenSupported => true;

  @override
  bool get isFullscreen => _isFullscreen;

  FullScreenServiceIO();

  @override
  Future<void> init() => Future<void>.value();

  @override
  Future<void> disposePlatform() async {
    await _fullscreenController.close();
    await _fullscreenSupportedController.close();
  }

  @override
  Future<void> enterPlatformFullscreen() async {
    await _setLandscapeOrientation();
    _isFullscreen = true;
    _fullscreenController.add(_isFullscreen);
  }

  @override
  Future<void> exitPlatformFullscreen() async {
    await _setAllDevicesOrientation();
    _isFullscreen = false;
    _fullscreenController.add(_isFullscreen);
  }

  Future<void> _setAllDevicesOrientation() async {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    await SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.edgeToEdge,
    );
  }

  Future<void> _setLandscapeOrientation() async {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    await SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.immersiveSticky,
    );
  }
}
