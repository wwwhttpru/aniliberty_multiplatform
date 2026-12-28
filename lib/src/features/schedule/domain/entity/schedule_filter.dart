import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';

/// Matches all available release names without reordering days or episodes.
extension ScheduleFilter on AnimeSchedulePublishListModel {
  List<AnimeSchedulePublishModel> matchingDays(String query) {
    final text = query.trim().toLowerCase();
    if (text.isEmpty) return publishSchedules;

    bool matches(AnimeScheduleModel entry) {
      final name = entry.release.name;
      return [
        name.main,
        ?name.english,
        ?name.alternative,
      ].any((name) => name.toLowerCase().contains(text));
    }

    return publishSchedules
        .map(
          (day) =>
              day.copyWith(schedules: day.schedules.where(matches).toList()),
        )
        .where((day) => day.schedules.isNotEmpty)
        .toList(growable: false);
  }
}
