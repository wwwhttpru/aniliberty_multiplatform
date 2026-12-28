import 'dart:async';
import 'dart:io';

import 'package:desktop_webview_window/desktop_webview_window.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

/// WebView2 and WebKitGTK load the official watch page in a native window.
/// Build the URL from a validated ID rather than forwarding arbitrary links.
Future<bool> openDesktopVideo(String id) async {
  if (!Platform.isWindows && !Platform.isLinux) return false;
  if (!RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(id)) return false;
  try {
    if (!await WebviewWindow.isWebviewAvailable()) return false;
    final options = Platform.isWindows
        ? WindowsWebviewOptions(
            userDataFolder: path.join(
              (await getApplicationSupportDirectory()).path,
              'video-webview',
            ),
            denyCameraAndMicrophone: true,
          )
        : const WindowsWebviewOptions();
    final window = await WebviewWindow.create(
      configuration: CreateConfiguration(
        title: 'AniLiberty · YouTube',
        windowWidth: 960,
        windowHeight: 640,
        windows: options,
      ),
    );
    return await launchVideoWindow(window, id);
  } on Exception {
    return false;
  } on Object catch (error) {
    // The plugin reports failure to allocate a native browser ID as StateError.
    if (error is! StateError) rethrow;
    return false;
  }
}

/// A successful launch request only acknowledges native dispatch. Wait for the
/// first document, a blocked redirect, a network failure or a user dismissal.
Future<bool> launchVideoWindow(Webview window, String id) async {
  final ready = Completer<bool>();
  void finish(bool opened) {
    if (!ready.isCompleted) ready.complete(opened);
  }

  bool allow(String url) {
    final allowed = allowsVideoNavigation(url, id);
    if (!allowed) finish(false);
    return allowed;
  }

  final navigation = window.navigationState;
  void checkPage() {
    final page = navigation.value;
    if (!page.isLoading && allowsVideoNavigation(page.url ?? '', id)) {
      finish(true);
    }
  }

  navigation.addListener(checkPage);
  final errors = window.onLoadError.listen(
    (_) => finish(false),
    // A user closing the window should not open a second browser.
    onDone: () => finish(true),
  );
  var handled = false;
  try {
    await window.setOnUrlRequestCallback(allow);
    await window.launch(
      Uri.https('www.youtube.com', '/watch', {'v': id}).toString(),
    );
    handled = await ready.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () => false,
    );
    return handled;
  } on Exception {
    return false;
  } on Object catch (error) {
    // The plugin throws StateError on dispatch to an already closed window.
    if (error is! StateError) rethrow;
    handled = window.nativeWindowHandle == 0;
    return handled;
  } finally {
    navigation.removeListener(checkPage);
    await errors.cancel();
    if (!handled) {
      try {
        await window.close();
      } on PlatformException {
        // The native window has already closed.
      } on MissingPluginException {
        // The platform has no remaining native handler.
      }
    }
  }
}

bool allowsVideoNavigation(String url, String id) {
  try {
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.scheme == 'https' &&
        !uri.hasPort &&
        uri.userInfo.isEmpty &&
        uri.host == 'www.youtube.com' &&
        uri.path == '/watch' &&
        uri.queryParametersAll['v']?.length == 1 &&
        uri.queryParameters['v'] == id;
  } on FormatException {
    return false;
  }
}
