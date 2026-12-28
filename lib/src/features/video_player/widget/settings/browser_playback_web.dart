import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:aniliberty_multiplatform/src/features/video_player/widget/settings/browser_playback_api.dart';
import 'package:web/web.dart' as web;

/// video_player_web_hls 1.3 registers its HTMLVideoElement with this prefix.
/// The plugin exposes no public element getter. Fail closed if switching
/// streams has left more than one candidate in the document.
BrowserPlayback? currentVideo() {
  final elements = web.document.querySelectorAll('video[id^="videoElement-"]');
  if (elements.length != 1) return null;
  final element = elements.item(0);
  if (element == null || !element.isA<web.HTMLVideoElement>()) return null;
  final video = element as web.HTMLVideoElement;
  if (video.readyState < 1) return null;
  return _WebPlayback(video);
}

final class _WebPlayback implements BrowserPlayback {
  final web.HTMLVideoElement _video;
  const _WebPlayback(this._video);

  @override
  bool get supportsPictureInPicture =>
      _video.isConnected &&
      web.document.has('pictureInPictureEnabled') &&
      web.document.pictureInPictureEnabled &&
      web.document.has('exitPictureInPicture') &&
      _video.has('requestPictureInPicture') &&
      (!_video.has('disablePictureInPicture') ||
          !_video.disablePictureInPicture);

  @override
  bool get inPictureInPicture => web.document.pictureInPictureElement == _video;

  @override
  bool get supportsRemote =>
      _video.isConnected &&
      web.window.isSecureContext &&
      _video.has('remote') &&
      _video.remote.has('prompt') &&
      (!_video.has('disableRemotePlayback') || !_video.disableRemotePlayback);

  @override
  Future<void> togglePictureInPicture() async {
    if (!supportsPictureInPicture) throw const _Unavailable();
    await _request(
      () => inPictureInPicture
          ? web.document.exitPictureInPicture()
          : _video.requestPictureInPicture(),
    );
  }

  @override
  Future<void> chooseDevice() async {
    if (!supportsRemote) throw const _Unavailable();
    await _request(() => _video.remote.prompt(), chooser: true);
  }

  // Both APIs require transient activation. Do not await before dispatching.
  Future<void> _request(
    JSPromise<JSAny?> Function() action, {
    bool chooser = false,
  }) async {
    try {
      await action().toDart;
    } on Object catch (error, stack) {
      // The chooser rejects its promise when dismissed by the user.
      if (chooser && error.isA<web.DOMException>()) {
        final exception = error as web.DOMException;
        if (exception.name == 'NotAllowedError' ||
            exception.name == 'AbortError') {
          return;
        }
      }
      Error.throwWithStackTrace(_Unavailable(error), stack);
    }
  }
}

final class _Unavailable implements Exception {
  final Object? cause;
  const _Unavailable([this.cause]);
}
