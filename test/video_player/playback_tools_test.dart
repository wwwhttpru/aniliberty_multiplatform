import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/data/convert/player_converter.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/component/playback_tools.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/settings/browser_playback.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/release_fixture.dart';

final _episode = AnimeReleaseEpisodeModel(
  id: 'private-id',
  name: 'Private title',
  ordinal: 1.5,
  opening: const AnimeReleaseEpisodeSkips(),
  ending: const AnimeReleaseEpisodeSkips(),
  preview: const PosterPreviewModel(optimized: PosterPreviewOptimizedModel()),
  hls720: 'https://example.invalid/stream?key=private',
  rutubeId: 'rutube-test',
  youtubeId: 'youtube-test',
  duration: 30,
  updatedAt: DateTime.utc(2025),
  sortOrder: 1,
);

final class _Browser implements BrowserPlayback {
  @override
  bool supportsPictureInPicture = true;
  @override
  bool supportsRemote = true;
  @override
  bool inPictureInPicture = false;
  bool rejectRemote = false;
  int prompts = 0;

  @override
  Future<void> togglePictureInPicture() async {
    inPictureInPicture = !inPictureInPicture;
  }

  @override
  Future<void> chooseDevice() async {
    prompts++;
    if (rejectRemote) throw const FormatException('Private browser error');
  }
}

void main() {
  const converter = PlayerConverter();
  final release = discoveryRelease(7).copyWith(
    episodes: [_episode],
    externalPlayer: '//player.example.invalid/a?token=private',
  );
  final episode = converter
      .releaseFromAnimeRelease(release)
      .episodes
      .singleOrNull;

  test('alternative sources never use the stream as an external URL', () {
    final alternatives = episode?.alternatives ?? fail('Missing episode');
    expect(alternatives.map((player) => player.origin), [
      PlayerOrigin.rutube,
      PlayerOrigin.youtube,
      PlayerOrigin.external,
    ]);
    expect(alternatives.map((player) => player.destination.toString()), [
      'https://rutube.ru/video/rutube-test/',
      'https://www.youtube.com/watch?v=youtube-test',
      'https://player.example.invalid/a?token=private',
    ]);
  });

  test('invalid origins and episode IDs cannot become outbound links', () {
    for (final external in [
      'javascript:alert(1)',
      'https://name:secret@example.invalid/',
      'http://example.invalid',
      '/relative',
    ]) {
      final item = converter.episodeFromReleaseEpisodeModel(
        _episode.copyWith(rutubeId: '../video', youtubeId: '?token=private'),
        externalPlayer: external,
      );
      expect(item.alternatives, isEmpty);
    }
  });

  test('regional and rights restrictions expose no alternative players', () {
    for (final blocked in [
      release.copyWith(isBlockedByGeo: true),
      release.copyWith(isBlockedByCopyrights: true),
    ]) {
      expect(converter.releaseFromAnimeRelease(blocked).episodes, isEmpty);
    }
  });

  test('reports contain a fixed set of fields, never server-provided text', () {
    final report = playbackReport(
      PlaybackStage.playbackError,
      episode: episode,
      quality: VideoQuality.auto,
    );
    expect(report, contains('Серия 1.5'));
    expect(report, contains('720p'));
    expect(report, contains('Авто'));
    expect(report.toLowerCase(), isNot(contains('private')));
    expect(report, isNot(contains('://')));
    expect(report, isNot(contains('example.invalid')));
    expect(report, isNot(contains('token=')));
  });

  Future<void> show(WidgetTester tester, Widget content) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.7)),
            child: SingleChildScrollView(child: content),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a narrow screen previews the report before copying locally', (
    tester,
  ) async {
    Object? copied;
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = call.arguments;
        return null;
      });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await show(
      tester,
      PlaybackTools(stage: PlaybackStage.noStream, episode: episode),
    );
    expect(find.text('Смотреть в другом плеере'), findsOneWidget);
    await tester.tap(find.text('Отчёт для поддержки'));
    await tester.pumpAndSettle();
    expect(copied, isNull);
    await tester.tap(find.text('Скопировать'));
    await tester.pumpAndSettle();
    expect(copied, {
      'text': playbackReport(PlaybackStage.noStream, episode: episode),
    });
    expect(find.text('Отчёт скопирован'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hidden browser capabilities produce no controls', (
    tester,
  ) async {
    final video = _Browser()
      ..supportsPictureInPicture = false
      ..supportsRemote = false;
    await show(tester, BrowserPlaybackButtons(playback: video));
    expect(find.byType(OutlinedButton), findsNothing);
    expect(video.prompts, 0);
  });

  testWidgets('the user can enter and leave picture-in-picture', (
    tester,
  ) async {
    final video = _Browser();
    await show(tester, BrowserPlaybackButtons(playback: video));
    await tester.tap(find.text('Мини-плеер'));
    await tester.pumpAndSettle();
    expect(video.inPictureInPicture, isTrue);
    await tester.tap(find.text('Вернуть в окно'));
    await tester.pumpAndSettle();
    expect(video.inPictureInPicture, isFalse);
    expect(video.prompts, 0);
  });

  testWidgets('the chooser is user-initiated and browser errors stay private', (
    tester,
  ) async {
    final video = _Browser()..rejectRemote = true;
    await show(tester, BrowserPlaybackButtons(playback: video));
    expect(video.prompts, 0);
    await tester.tap(find.text('Трансляция'));
    await tester.pumpAndSettle();
    expect(video.prompts, 1);
    expect(find.textContaining('Трансляция недоступна'), findsOneWidget);
    expect(find.textContaining('Private browser error'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
