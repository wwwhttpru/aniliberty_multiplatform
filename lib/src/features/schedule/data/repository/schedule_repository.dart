import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/data/datasource/datasource.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/domain/domain.dart';
import 'package:meta/meta.dart';

@immutable
class ScheduleRepository implements IScheduleRepository {
  final IScheduleRemoteDB _remoteDB;

  const ScheduleRepository({required this._remoteDB});

  @override
  Future<AnimeScheduleNowModel> readScheduleNowFromNetwork() =>
      _remoteDB.getScheduleNow();

  @override
  Future<AnimeSchedulePublishListModel> readScheduleWeekFromNetwork() async {
    final weekData = await _remoteDB.getScheduleWeek();

    final groupedSchedules =
        <AnimeReleasePublishDayModel, List<AnimeScheduleModel>>{};

    for (final schedule in weekData.schedules) {
      final publishDay = schedule.release.publishDay;
      groupedSchedules.putIfAbsent(publishDay, () => []).add(schedule);
    }

    // Keep the API order within a day. Editing a release does not reschedule it.
    final publishSchedules =
        groupedSchedules.entries
            .map(
              (entry) => AnimeSchedulePublishModel(
                publishDay: entry.key,
                schedules: List<AnimeScheduleModel>.unmodifiable(entry.value),
              ),
            )
            .toList()
          ..sort((a, b) => a.publishDay.value.compareTo(b.publishDay.value));

    return AnimeSchedulePublishListModel(
      publishSchedules: List<AnimeSchedulePublishModel>.unmodifiable(
        publishSchedules,
      ),
    );
  }
}
