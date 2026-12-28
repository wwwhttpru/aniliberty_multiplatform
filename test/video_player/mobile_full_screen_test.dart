import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/video_player/domain/service/full_screen/full_screen_service_io.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('restore while platform changes orientation', (tester) async {
    final service = FullScreenServiceIO();
    final orientation = Completer<void>();
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);
        if (call.method == 'SystemChrome.setPreferredOrientations') {
          await orientation.future;
        }
        return null;
      },
    );
    await service.init();
    final pending = service.enterFullscreen();
    await tester.pump();
    final restore = service.restoreWindow();
    orientation.complete();
    await tester.pump();
    await Future.wait([pending, restore]);
    expect(calls.lastOrNull?.arguments, 'SystemUiMode.edgeToEdge');
    final orientations = calls.where(
      (call) => call.method == 'SystemChrome.setPreferredOrientations',
    );
    expect(
      orientations.lastOrNull?.arguments,
      contains('DeviceOrientation.portraitUp'),
    );
    expect(service.isFullscreen, isFalse);
    await service.dispose();
  });
}
