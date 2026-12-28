import 'package:aniliberty_multiplatform/src/core/adaptive/adaptive_scope.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/settings/playback_settings.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/widget.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'playback_fakes.dart';

void main() {
  testWidgets('a failed episode can be reloaded and reports absent streams', (
    tester,
  ) async {
    final repository = FakeRepository(
      release([
        episode('1', hls: const PlayerHls(fhd: null, hd: null, sd: null)),
      ]),
    )..unavailable = true;
    final scope = await _scope(repository);
    await scope.controllerSM.setEmpty();
    await tester.pumpWidget(_app(scope, const VideoPlayerScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Не удалось загрузить эпизод'), findsOneWidget);
    repository.unavailable = false;
    await tester.tap(find.text('Повторить'));
    await tester.pumpAndSettle();
    expect(find.text('У эпизода нет доступных видеопотоков'), findsOneWidget);
    expect(find.text('Выбрать эпизод'), findsOneWidget);
  });

  testWidgets('a restricted episode never invites retry or playback', (
    tester,
  ) async {
    final scope = await _scope(
      FakeRepository(release([], restriction: PlaybackRestriction.geography)),
    );
    await tester.pumpWidget(_app(scope, const VideoPlayerScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Эпизод недоступен в вашем регионе'), findsOneWidget);
    expect(find.text('Повторить'), findsNothing);
    expect(find.byType(PlayPauseButton), findsNothing);
  });

  for (final size in [const Size(320, 640), const Size(1024, 600)]) {
    testWidgets('playback controls fit ${size.width} logical pixels', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final scope = await _scope(
        FakeRepository(release([episode('1', ordinal: 1.5)])),
      );
      await scope.titleEpisodeSM.read();
      await tester.pumpWidget(
        _app(
          scope,
          const Scaffold(body: PlayerControlOverlay(child: SizedBox.expand())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Эпизод 1.5'), findsOneWidget);
      expect(find.byType(PlayPauseButton), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('TV mode uses large buttons, arrows and enter', (tester) async {
    final scope = await _scope(FakeRepository(release([episode('1')])));
    await scope.titleEpisodeSM.read();
    scope.preferences.settings.createOrUpdate(
      scope.preferences.value.withOption(PlaybackOption.tvMode, true),
    );
    await scope.controllerSM.setHlsUri(
      Uri.parse('https://example.test/stream'),
    );
    await tester.pumpWidget(
      _app(
        scope,
        const Scaffold(body: PlayerControlOverlay(child: SizedBox.expand())),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(PlayPauseButton)).height,
      greaterThanOrEqualTo(64),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(scope.infoSM.state.position, const Duration(seconds: 10));
  });

  testWidgets('countdown pauses with the video and can be cancelled', (
    tester,
  ) async {
    final scope = await _scope(FakeRepository(release([episode('1')])));
    await scope.titleEpisodeSM.read();
    scope.preferences.settings.createOrUpdate(
      scope.preferences.value.withOption(PlaybackOption.skipOpening, true),
    );
    await scope.controllerSM.setHlsUri(
      Uri.parse('https://example.test/stream'),
    );
    await scope.controlWM.seekTo(const Duration(seconds: 5));
    await tester.pumpWidget(_app(scope, const Scaffold(body: SkipButton())));
    await tester.pumpAndSettle();
    expect(find.text('Пропустить через 5 с'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await scope.controlWM.pause();
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('Пропустить через 3 с'), findsOneWidget);
    await tester.tap(find.text('Отмена'));
    await scope.controlWM.play();
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    expect(scope.infoSM.state.position, const Duration(seconds: 5));
    await tester.tap(find.text('Пропустить'));
    await tester.pump();
    expect(scope.infoSM.state.position, const Duration(seconds: 10));
  });

  for (final immediate in [true, false]) {
    testWidgets('only selected segments are skipped (immediate $immediate)', (
      tester,
    ) async {
      final scope = await _scope(FakeRepository(release([episode('1')])));
      await scope.titleEpisodeSM.read();
      scope.preferences.settings.createOrUpdate(
        scope.preferences.value
            .withOption(PlaybackOption.skipEnding, true)
            .withOption(PlaybackOption.skipImmediately, immediate),
      );
      await scope.controllerSM.setHlsUri(
        Uri.parse('https://example.test/stream'),
      );
      await scope.controlWM.seekTo(const Duration(seconds: 5));
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      expect(scope.infoSM.state.position, const Duration(seconds: 5));
      await scope.controlWM.seekTo(const Duration(seconds: 50));
      await tester.pump();
      if (!immediate) {
        expect(scope.infoSM.state.position, const Duration(seconds: 50));
        await tester.pump(const Duration(seconds: 5));
      }
      expect(scope.infoSM.state.position, const Duration(seconds: 60));
      await scope.controlWM.seekTo(const Duration(seconds: 52));
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      expect(scope.infoSM.state.position, const Duration(seconds: 52));
    });
  }

  testWidgets('playback settings control speed, sound and episode advance', (
    tester,
  ) async {
    final scope = await _scope(FakeRepository(release([episode('1')])));
    await scope.controllerSM.setHlsUri(
      Uri.parse('https://example.test/stream'),
    );
    await tester.pumpWidget(
      _app(
        scope,
        const Scaffold(body: SingleChildScrollView(child: PlaybackSettings())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('1.5×'));
    await tester.tap(find.byTooltip('Выключить звук'));
    await tester.tap(find.text('Автопереход к следующему эпизоду'));
    await tester.pumpAndSettle();
    expect(scope.infoSM.state.playbackSpeed, 1.5);
    expect(scope.infoSM.state.volume, 0);
    expect(scope.preferences.value[PlaybackOption.autoAdvance], isFalse);
  });
}

Widget _app(_Scope scope, Widget child) => MaterialApp(
  home: AdaptiveScope(
    child: PlayerEpisodeScope(
      episodeContainerSM: _Scopes(scope),
      episodeId: '1',
      child: child,
    ),
  ),
);

Future<_Scope> _scope(FakeRepository repository) async {
  final scope = _Scope(repository);
  await scope.infoSM.init();
  await scope.playbackSkip.init();
  addTearDown(scope.dispose);
  return scope;
}

class _Scopes extends Fake implements EpisodeContainerSM {
  final _Scope scope;

  _Scopes(this.scope);

  @override
  EpisodeContainerState get state => {'1': scope};

  @override
  Stream<EpisodeContainerState> get stream => const Stream.empty();
}

class _Scope extends Fake implements EpisodeContainerOutputScope {
  @override
  final preferences = fakePreferences();

  @override
  late final playbackSkip = PlaybackSkip(
    info: infoSM,
    title: titleEpisodeSM,
    preferences: preferences,
    seek: controlWM.seekTo,
  );

  @override
  final TitleEpisodeSM titleEpisodeSM;
  @override
  final VideoQualitySM videoQualitySM;
  @override
  final IFullScreenService fullScreenService = _FullScreen();

  @override
  late final VideoPlayerControllerManager controllerSM =
      VideoPlayerControllerManager(
        factory: FakeFactory(),
        preferences: preferences,
      );
  @override
  late final VideoPlayerInfoSM infoSM = VideoPlayerInfoSM(
    controllerReadable: controllerSM,
  );

  @override
  late final IVideoPlayerControlWM controlWM = VideoPlayerControlWM(
    controllerSM: controllerSM,
    titleEpisodeSM: titleEpisodeSM,
    fullScreenService: fullScreenService,
    preferences: preferences,
  );

  _Scope(FakeRepository repository)
    : titleEpisodeSM = TitleEpisodeSM(episodeId: '1', repository: repository),
      videoQualitySM = VideoQualitySM(repository: repository);

  Future<void> dispose() async {
    await playbackSkip.dispose();
    await infoSM.close();
    await controllerSM.close();
    await titleEpisodeSM.close();
    await videoQualitySM.close();
  }
}

class _FullScreen extends Fake implements IFullScreenService {
  @override
  bool get isFullscreen => false;
  @override
  bool get isFullscreenSupported => true;
  @override
  Stream<bool> get fullscreenStream => const Stream.empty();
  @override
  Stream<bool> get fullscreenSupportedStream => const Stream.empty();
}
