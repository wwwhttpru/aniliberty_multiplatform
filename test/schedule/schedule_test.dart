import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/data/datasource/schedule_remote_db.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/data/repository/schedule_repository.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/domain/entity/schedule_filter.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/widget/common/anime_schedule_grid_item.dart';
import 'package:flutter_test/flutter_test.dart';

import '../catalog/release_fixture.dart';

void main() {
  test(
    'week groups in weekday order and keeps API order inside a day',
    () async {
      final repository = ScheduleRepository(remoteDB: _ScheduleRemote());
      final week = await repository.readScheduleWeekFromNetwork();
      expect(week.publishSchedules.map((item) => item.publishDay.value), [
        1,
        3,
      ]);
      expect(
        week.publishSchedules
            .expand((item) => item.schedules)
            .map((entry) => entry.release.id),
        [2, 1, 3],
      );
    },
  );

  test(
    'weekly search excludes empty days and matches all known names',
    () async {
      final repository = ScheduleRepository(remoteDB: _ScheduleRemote());
      final week = await repository.readScheduleWeekFromNetwork();
      for (final query in [' мОрЕ ', 'ocean', 'SEa']) {
        final matches = week.matchingDays(query);
        expect(matches, hasLength(1));
        expect(matches.singleOrNull?.schedules.map((item) => item.release.id), [
          3,
        ]);
      }
      expect(week.matchingDays('missing'), isEmpty);
      expect(week.matchingDays(''), week.publishSchedules);
    },
  );

  test(
    'status keeps fractional numbers and prioritizes published episodes',
    () {
      final schedule = _entry(1, day: 1).copyWith(
        publishedReleaseEpisode: AnimeReleaseEpisodeModel(
          id: 'id',
          ordinal: 3.5,
          opening: const AnimeReleaseEpisodeSkips(),
          ending: const AnimeReleaseEpisodeSkips(),
          preview: const PosterPreviewModel(
            optimized: PosterPreviewOptimizedModel(),
          ),
          duration: 1200,
          updatedAt: DateTime.utc(2025),
          sortOrder: 3,
        ),
        nextReleaseEpisodeNumber: 4,
      );
      expect(schedule.statusLabel, 'Эпизод 3.5 из 12');
    },
  );

  test('expected episodes omit an unknown total', () {
    final schedule = _entry(1, day: 1);
    expect(
      schedule
          .copyWith(
            release: schedule.release.copyWith(episodesTotal: null),
            nextReleaseEpisodeNumber: 4,
          )
          .statusLabel,
      'Ждём 4-й',
    );
  });

  test('completed season takes priority over a next episode number', () {
    final schedule = _entry(1, day: 1);
    expect(
      schedule
          .copyWith(fullSeasonIsReleased: true, nextReleaseEpisodeNumber: 4)
          .statusLabel,
      'Полный сезон',
    );
  });
}

class _ScheduleRemote extends Fake implements IScheduleRemoteDB {
  @override
  Future<AnimeScheduleWeekModel> getScheduleWeek() async =>
      AnimeScheduleWeekModel(
        schedules: [
          _entry(
            3,
            day: 3,
            name: const AnimeReleaseNameModel(
              main: 'Море',
              english: 'Ocean',
              alternative: 'Sea',
            ),
          ),
          _entry(2, day: 1),
          _entry(1, day: 1),
        ],
      );
}

AnimeScheduleModel _entry(
  int id, {
  required int day,
  AnimeReleaseNameModel name = const AnimeReleaseNameModel(main: 'Forest'),
}) => AnimeScheduleModel(
  fullSeasonIsReleased: false,
  release: discoveryRelease(id, day: day, name: name),
);
