import 'package:aniliberty_multiplatform/src/features/video_player/widget/settings/browser_playback_api.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/settings/browser_playback_stub.dart'
    if (dart.library.js_interop) 'package:aniliberty_multiplatform/src/features/video_player/widget/settings/browser_playback_web.dart'
    as platform;
import 'package:material_ui/material_ui.dart';

export 'package:aniliberty_multiplatform/src/features/video_player/widget/settings/browser_playback_api.dart';

const _miniPlayerError = 'Браузер не смог переключить мини-плеер';

bool isPictureInPictureSupported(BuildContext context) =>
    context.mounted &&
    (platform.currentVideo()?.supportsPictureInPicture ?? false);

/// Resolve the element at key press time, after initialization and any
/// changes of episode or quality that replace the HTMLVideoElement.
Future<void> togglePlayerPictureInPicture(BuildContext context) async {
  if (!context.mounted) return;
  final video = platform.currentVideo();
  if (video == null || !video.supportsPictureInPicture) return;
  try {
    await video.togglePictureInPicture();
  } on Exception {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(_miniPlayerError)),
      );
    }
  }
}

class BrowserPlaybackButtons extends StatefulWidget {
  final BrowserPlayback playback;
  const BrowserPlaybackButtons({required this.playback, super.key});

  static Widget forCurrentVideo() {
    final playback = platform.currentVideo();
    if (playback == null) return const SizedBox.shrink();
    return BrowserPlaybackButtons(playback: playback);
  }

  @override
  State<BrowserPlaybackButtons> createState() => _BrowserPlaybackButtonsState();
}

class _BrowserPlaybackButtonsState extends State<BrowserPlaybackButtons> {
  bool _busy = false;

  Future<void> _open(Future<void> Function() action, String message) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final video = widget.playback;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (video.supportsPictureInPicture)
          OutlinedButton.icon(
            icon: const Icon(Icons.picture_in_picture_alt),
            label: Text(
              video.inPictureInPicture ? 'Вернуть в окно' : 'Мини-плеер',
            ),
            onPressed: _busy
                ? null
                : () => _open(
                    video.togglePictureInPicture,
                    _miniPlayerError,
                  ),
          ),
        if (video.supportsRemote)
          OutlinedButton.icon(
            icon: const Icon(Icons.cast),
            label: const Text('Трансляция'),
            onPressed: _busy
                ? null
                : () => _open(
                    video.chooseDevice,
                    'Трансляция недоступна для этого видео или устройства',
                  ),
          ),
      ],
    );
  }
}
