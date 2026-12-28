import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/widget/common/anime_schedule_grid_item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/discovery_host.dart';
import '../catalog/release_fixture.dart';

void main() {
  final episode = AnimeReleaseEpisodeModel(
    id: 'published',
    ordinal: 5,
    opening: const AnimeReleaseEpisodeSkips(),
    ending: const AnimeReleaseEpisodeSkips(),
    preview: const PosterPreviewModel(optimized: PosterPreviewOptimizedModel()),
    duration: 1200,
    updatedAt: DateTime.utc(2025),
    sortOrder: 5,
  );
  final schedule = AnimeScheduleModel(
    release: discoveryRelease(1)
        .copyWith(notification: 'Выходит по мере готовности'),
    fullSeasonIsReleased: false,
    publishedReleaseEpisode: episode,
  );

  testWidgets('a published episode and its release have separate actions', (
    tester,
  ) async {
    final scope = _Scope();
    await tester.pumpWidget(_card(scope, schedule));
    expect(find.text('Эпизод 5 из 12'), findsOneWidget);
    expect(find.text('Выходит по мере готовности'), findsOneWidget);
    await tester.tap(find.byTooltip('Смотреть эпизод 5'));
    expect(scope.navigationInteractor.episode, 'published');
    await tester.tap(find.byType(AnimeScheduleGridItem));
    expect(scope.navigationInteractor.release, 'release-1');
  });
  testWidgets(
    'schedule and feed share an accessible rating and poster layout',
    (tester) async {
      final release = schedule.release.copyWith(
        rating: const AnimeReleaseRating(votes: 12, average: 8.3),
      );
      final scope = _Scope();
      await tester.pumpWidget(
        discoveryHost<ReleasesContainerOutputScope>(
          scope,
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Row(
              children: [
                SizedBox(
                  width: 132,
                  height: 190,
                  child: ReleaseGridItem(animeRelease: release),
                ),
                SizedBox(
                  width: 132,
                  height: 190,
                  child: AnimeScheduleGridItem(
                    animeSchedule: schedule.copyWith(release: release),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('★ 8.3'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('blocked releases have no direct play action', (tester) async {
    final blocked = schedule.copyWith(
      release: schedule.release.copyWith(isBlockedByGeo: true),
    );
    await tester.pumpWidget(_card(_Scope(), blocked));
    expect(find.byTooltip('Смотреть эпизод 5'), findsNothing);
  });
}

Widget _card(_Scope scope, AnimeScheduleModel schedule) =>
    discoveryHost<ReleasesContainerOutputScope>(
      scope,
      SizedBox(
        width: 145,
        height: 204,
        child: AnimeScheduleGridItem(animeSchedule: schedule),
      ),
    );

class _Scope extends Fake implements ReleasesContainerOutputScope {
  @override
  final _Navigation navigationInteractor = _Navigation();
}

class _Navigation extends Fake implements IReleasesNavigationInteractor {
  String? episode;
  String? release;

  @override
  void openRelease(String aliasOrId) => release = aliasOrId;

  @override
  void openEpisode(String episodeId) => episode = episodeId;
}
