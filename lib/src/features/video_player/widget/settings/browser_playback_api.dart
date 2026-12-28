/// Browser-provided actions for the currently attached video. Discovery,
/// connection and media routing are owned by the user agent.
abstract interface class BrowserPlayback {
  bool get supportsPictureInPicture;
  bool get supportsRemote;
  bool get inPictureInPicture;
  Future<void> togglePictureInPicture();
  Future<void> chooseDevice();
}
