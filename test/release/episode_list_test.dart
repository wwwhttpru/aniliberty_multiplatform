import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/release/episode_list.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/release/release_episodes_layout.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/release/release_statistics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/release_fixture.dart';

void main() {
  test('specials retain their fractional number in server order', () {
    final episodes = [
      _episode(ordinal: 2, order: 3),
      _episode(ordinal: 1.5, order: 2),
      _episode(ordinal: 1, order: 1),
    ];
    final rows = episodeRows(
      episodes: episodes,
      total: 3,
      query: '',
      newestFirst: false,
    );
    expect(rows.map((row) => row.number), ['1', '1.5', '2', '3']);
    expect(rows.lastOrNull?.episode, isNull);
    expect(episodes.map((episode) => episode.ordinal), [2, 1.5, 1]);
  });

  test('search matches translated titles in reversed order', () {
    final rows = episodeRows(
      episodes: [
        _episode(ordinal: 1, order: 1).copyWith(nameEnglish: 'Blue sky'),
        _episode(ordinal: 2, order: 2).copyWith(name: 'Blue'),
        _episode(ordinal: 3, order: 3).copyWith(name: 'Green'),
      ],
      total: null,
      query: '  BLUE ',
      newestFirst: true,
    );
    expect(rows.map((row) => row.number), ['2', '1']);
  });

  test('future episode search excludes already published episodes', () {
    final rows = episodeRows(
      episodes: [_episode(ordinal: 9, order: 1)],
      total: 10,
      query: '10',
      newestFirst: false,
    );
    expect(rows, [(number: '10', episode: null)]);
  });

  testWidgets('a restricted release cannot open an episode', (tester) async {
    final release = discoveryRelease(1).copyWith(
      episodes: [_episode(ordinal: 1, order: 1)],
      isBlockedByGeo: true,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [ReleaseEpisodesLayout(releaseModel: release)],
          ),
        ),
      ),
    );
    expect(find.text('Релиз недоступен в вашем регионе'), findsOneWidget);
    expect(find.byIcon(Icons.play_circle_outline), findsNothing);
  });

  testWidgets('announced episodes are searchable and cannot be played', (
    tester,
  ) async {
    final release = discoveryRelease(1)
        .copyWith(episodes: [], episodesTotal: 3);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [ReleaseEpisodesLayout(releaseModel: release)],
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), '3');
    await tester.pump();
    expect(find.text('Эпизод 3'), findsOneWidget);
    expect(find.text('Эпизод 1'), findsNothing);
    expect(tester.widget<ListTile>(find.byType(ListTile)).enabled, isFalse);
  });

  testWidgets('public ratings show distribution and collection counts', (
    tester,
  ) async {
    final release = discoveryRelease(1).copyWith(
      watchingCount: 123,
      rating: const AnimeReleaseRating(
        average: 8,
        votes: 4,
        distribution: {'8': 4},
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ReleaseStatistics(release: release)),
      ),
    );
    await tester.tap(find.text('Статистика'));
    await tester.pumpAndSettle();
    expect(find.text('Смотрю: 123'), findsOneWidget);
    expect(find.text('Оценки AniLiberty · 4'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      1,
    );
  });
}

AnimeReleaseEpisodeModel _episode({
  required double ordinal,
  required int order,
}) => AnimeReleaseEpisodeModel(
  id: 'episode-$order',
  ordinal: ordinal,
  opening: const AnimeReleaseEpisodeSkips(),
  ending: const AnimeReleaseEpisodeSkips(),
  preview: const PosterPreviewModel(optimized: PosterPreviewOptimizedModel()),
  duration: 1440,
  updatedAt: DateTime.utc(2026),
  sortOrder: order,
);
