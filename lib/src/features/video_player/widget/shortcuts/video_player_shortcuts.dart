import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/video_player/widget/scope/scope.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/settings/browser_playback.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// VideoPlayerShortcuts provides keyboard shortcuts for video player control.
class VideoPlayerShortcuts extends StatelessWidget {
  final Widget child;

  const VideoPlayerShortcuts({required this.child, super.key});

  @override
  Widget build(BuildContext context) {
    final shortcuts = PlayerEpisodeScope.shortcutsOf(context);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(
          LogicalKeyboardKey.keyP,
          includeRepeats: false,
        ): () {
          if (isPictureInPictureSupported(context)) {
            unawaited(togglePlayerPictureInPicture(context));
          }
        },
      },
      child: Shortcuts(
        shortcuts: shortcuts.shortcuts,
        child: Actions(
          actions: shortcuts.actions,
          child: Focus(autofocus: true, child: child),
        ),
      ),
    );
  }
}
