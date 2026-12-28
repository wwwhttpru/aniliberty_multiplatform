import 'dart:io';

import 'package:video_player_media_kit/video_player_media_kit.dart';
import 'package:window_manager/window_manager.dart';

/// Preserve the platform video_player implementation on Apple and Android.
Future<void> initializeDesktopPlayback() async {
  if (Platform.isWindows || Platform.isLinux) {
    VideoPlayerMediaKit.ensureInitialized(windows: true, linux: true);
  }
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    await windowManager.ensureInitialized();
  }
}
