import 'package:aniliberty_multiplatform/src/core/adaptive/adaptive_scope.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/shortcuts/video_player_shortcuts.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/widget.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'playback_fakes.dart';

class _FullScreen extends Fake implements IFullScreenService {
  @override
  bool isFullscreen = false;
  @override
  bool get isFullscreenSupported => true;
  @override
  Stream<bool> get fullscreenStream => const Stream.empty();
  @override
  Stream<bool> get fullscreenSupportedStream => const Stream.empty();
  @override
  Future<void> toggleFullscreen() async => isFullscreen = !isFullscreen;
}

class _Container extends Fake implements EpisodeContainerSM {
  final _Player player;
  _Container(this.player);
  @override
  EpisodeContainerState get state => {'one': player};
  @override
  Stream<EpisodeContainerState> get stream => const Stream.empty();
}

class _Player extends Fake implements EpisodeContainerOutputScope {
  @override
  final preferences = fakePreferences();
  @override
  final _FullScreen fullScreenService = _FullScreen();
  @override
  final titleEpisodeSM = TitleEpisodeSM(
    episodeId: 'one',
    repository: FakeRepository(release([episode('one')])),
  );
  @override
  late final controllerSM = VideoPlayerControllerManager(
    factory: FakeFactory(),
    preferences: preferences,
  );
  @override
  late final infoSM = VideoPlayerInfoSM(controllerReadable: controllerSM);
  @override
  late final controlWM = VideoPlayerControlWM(
    controllerSM: controllerSM,
    titleEpisodeSM: titleEpisodeSM,
    fullScreenService: fullScreenService,
    preferences: preferences,
  );
  @override
  late final VideoShortcuts shortcuts = VideoShortcuts(controlWM: controlWM);
  @override
  late final playbackSkip = PlaybackSkip(
    info: infoSM,
    title: titleEpisodeSM,
    preferences: preferences,
    seek: controlWM.seekTo,
  );

  Future<void> dispose() async {
    await shortcuts.dispose();
    await playbackSkip.dispose();
    await infoSM.close();
    await controllerSM.close();
    await titleEpisodeSM.close();
  }
}

Future<_Player> _open(WidgetTester tester) async {
  final player = _Player();
  await player.infoSM.init();
  await player.shortcuts.init();
  await player.playbackSkip.init();
  await player.titleEpisodeSM.read();
  await player.controllerSM.setHlsUri(Uri.parse('https://example.test/stream'));
  addTearDown(player.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: AdaptiveScope(
        child: PlayerEpisodeScope(
          episodeContainerSM: _Container(player),
          episodeId: 'one',
          child: const Scaffold(
            body: PlayerControlOverlay(
              child: VideoPlayerShortcuts(child: SizedBox.expand()),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return player;
}

Future<void> _twice(WidgetTester tester, Offset point) async {
  await tester.tapAt(point);
  await tester.pump(const Duration(milliseconds: 80));
  await tester.tapAt(point);
  await tester.pump();
}

void main() {
  testWidgets(
    'side double taps and buttons seek ten seconds, center toggles fullscreen',
    (tester) async {
      final player = await _open(tester);
      await _twice(tester, const Offset(730, 185));
      expect(player.infoSM.state.position, const Duration(seconds: 10));
      expect(find.text('+10 с'), findsOneWidget);
      await _twice(tester, const Offset(40, 185));
      expect(player.infoSM.state.position, Duration.zero);
      await _twice(tester, const Offset(400, 185));
      expect(player.fullScreenService.isFullscreen, isTrue);
      await tester.tap(find.byTooltip('Вперёд на 10 секунд'));
      await tester.pumpAndSettle();
      expect(player.infoSM.state.position, const Duration(seconds: 10));
      await tester.tap(find.byTooltip('Назад на 10 секунд'));
      await tester.pumpAndSettle();
      expect(player.infoSM.state.position, Duration.zero);
    },
  );

  testWidgets(
    'hold doubles rate transiently and restores on release or cancellation',
    (tester) async {
      final player = await _open(tester);
      await player.controlWM.setPlaybackSpeed(1.5);
      await tester.pumpAndSettle();
      final press = await tester.startGesture(const Offset(240, 190));
      await tester.pump(const Duration(milliseconds: 450));
      expect(player.infoSM.state.playbackSpeed, 2);
      expect(player.preferences.speed, 1.5);
      expect(find.text('2×'), findsOneWidget);
      await press.up();
      await tester.pump();
      expect(player.infoSM.state.playbackSpeed, 1.5);
      final cancelled = await tester.startGesture(const Offset(240, 190));
      await tester.pump(const Duration(milliseconds: 450));
      await cancelled.cancel();
      await tester.pump();
      expect(player.infoSM.state.playbackSpeed, 1.5);
      expect(find.text('2×'), findsNothing);
      await player.controlWM.pause();
      await tester.pump();
      final paused = await tester.startGesture(const Offset(240, 190));
      await tester.pump(const Duration(milliseconds: 450));
      expect(player.infoSM.state.playbackSpeed, 1.5);
      await paused.up();
    },
  );

  testWidgets(
    'horizontal drag previews without changing position until release and supports cancellation',
    (tester) async {
      final player = await _open(tester);
      final drag = await tester.startGesture(const Offset(240, 190));
      await drag.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(find.text('00:10'), findsWidgets);
      expect(player.infoSM.state.position, Duration.zero);
      await drag.up();
      await tester.pump();
      expect(player.infoSM.state.position, const Duration(seconds: 10));
      final cancelled = await tester.startGesture(const Offset(240, 190));
      await cancelled.moveBy(const Offset(300, 0));
      await tester.pump();
      await cancelled.cancel();
      await tester.pump();
      expect(player.infoSM.state.position, const Duration(seconds: 10));
      final rewind = await tester.startGesture(const Offset(240, 190));
      await rewind.moveBy(const Offset(-100, 0));
      await rewind.up();
      await tester.pump(kDoubleTapMinTime);
      expect(player.infoSM.state.position, Duration.zero);
    },
  );

  testWidgets(
    'keyboard commands use player actions and restore audible volume',
    (tester) async {
      final player = await _open(tester);
      Future<void> key(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      await key(LogicalKeyboardKey.keyK);
      expect(player.infoSM.state.isPlaying, isFalse);
      await key(LogicalKeyboardKey.space);
      expect(player.infoSM.state.isPlaying, isTrue);
      await key(LogicalKeyboardKey.arrowDown);
      expect(player.infoSM.state.volume, closeTo(0.9, 0.001));
      await key(LogicalKeyboardKey.keyM);
      expect(player.infoSM.state.volume, 0);
      await key(LogicalKeyboardKey.keyM);
      expect(player.infoSM.state.volume, closeTo(0.9, 0.001));
      await key(LogicalKeyboardKey.arrowUp);
      expect(player.infoSM.state.volume, 1);
      await key(LogicalKeyboardKey.arrowRight);
      expect(player.infoSM.state.position, const Duration(seconds: 10));
      await key(LogicalKeyboardKey.arrowLeft);
      expect(player.infoSM.state.position, Duration.zero);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await key(LogicalKeyboardKey.period);
      expect(player.infoSM.state.playbackSpeed, 1.25);
      await key(LogicalKeyboardKey.comma);
      expect(player.infoSM.state.playbackSpeed, 1);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await key(LogicalKeyboardKey.keyF);
      expect(player.fullScreenService.isFullscreen, isTrue);
      await key(LogicalKeyboardKey.keyP);
      expect(tester.takeException(), isNull);
    },
  );
}
