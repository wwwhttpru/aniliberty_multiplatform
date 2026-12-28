import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/video_content/widget/player/desktop_video.dart';
import 'package:desktop_webview_window/desktop_webview_window.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Window extends Fake implements Webview {
  final errors = StreamController<WebviewLoadError>.broadcast();
  @override
  int nativeWindowHandle = 1;
  @override
  final ValueNotifier<WebviewNavigationState> navigationState = ValueNotifier(
    const WebviewNavigationState(),
  );
  late final OnUrlRequestCallback? allow;
  late final void Function(String) load;
  bool closed = false;
  bool missing = false;

  @override
  Stream<WebviewLoadError> get onLoadError => errors.stream;
  @override
  Future<void> setOnUrlRequestCallback(OnUrlRequestCallback? callback) async {
    allow = callback;
  }

  @override
  Future<void> launch(
    String url, {
    bool triggerOnUrlRequestEvent = true,
  }) async {
    load(url);
  }

  @override
  Future<void> close() async {
    closed = true;
    if (missing) throw MissingPluginException();
  }

  Future<void> dispose() async {
    expect(errors.hasListener, isFalse);
    await errors.close();
    navigationState.dispose();
  }
}

void main() {
  const video = 'aBcd1234-56';
  late _Window window;
  setUp(() {
    window = _Window();
    addTearDown(window.dispose);
  });

  test('native dispatch waits for the selected document', () async {
    window.load = (url) {
      window.navigationState.value = WebviewNavigationState(url: url);
    };
    expect(await launchVideoWindow(window, video), isTrue);
    expect(window.closed, isFalse);
    expect(window.allow?.call('https://example.invalid'), isFalse);
  });

  test(
    'a blocked consent redirect falls back to the original source',
    () async {
      window.load = (_) {
        expect(window.allow?.call('https://consent.youtube.com/'), isFalse);
      };
      expect(await launchVideoWindow(window, video), isFalse);
      expect(window.closed, isTrue);
    },
  );

  test('a native failure cleans up even if the plugin disappeared', () async {
    window
      ..missing = true
      ..load = (_) => throw StateError('Closed');
    expect(await launchVideoWindow(window, video), isFalse);
    expect(window.closed, isTrue);
  });

  test('load errors close the window and request a fallback', () async {
    window.load = (url) => window.errors.add(
      WebviewLoadError(
        url: url,
        kind: WebviewLoadErrorKind.connection,
        description: 'unavailable',
      ),
    );
    expect(await launchVideoWindow(window, video), isFalse);
    expect(window.closed, isTrue);
  });

  test('closing during creation does not reopen the system browser', () async {
    window
      ..nativeWindowHandle = 0
      ..load = (_) => throw StateError('Closed');
    expect(await launchVideoWindow(window, video), isTrue);
    expect(window.closed, isFalse);
  });

  test('user dismissal suppresses browser fallback', () async {
    window.load = (_) => unawaited(window.errors.close());
    expect(await launchVideoWindow(window, video), isTrue);
    expect(window.closed, isFalse);
  });

  test('desktop player only permits the selected YouTube watch page', () {
    const id = 'aBcd1234-56';
    const target = 'https://www.youtube.com/watch?v=$id';
    expect(allowsVideoNavigation(target, id), isTrue);
    expect(allowsVideoNavigation('$target&t=50', id), isTrue);
    for (final url in [
      'http://www.youtube.com/watch?v=$id',
      'https://www.youtube.com/watch?v=other&v=$id',
      'https://www.youtube.com@host.invalid/watch?v=$id',
      'https://www.youtube.com/watch?v=other',
      'https://www.youtube.com/redirect?v=$id',
      'https://www.youtube.com/watch?v=%FF',
      'https://www.youtube.com:9999/watch?v=$id',
      'file:///watch?v=$id',
      'javascript:alert(1)',
    ]) {
      expect(allowsVideoNavigation(url, id), isFalse, reason: url);
    }
  });
}
