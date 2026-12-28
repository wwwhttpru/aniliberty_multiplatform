import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/feed/feed.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/widget/common/common.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/widget/scope/scope.dart';
import 'package:flutter/widgets.dart';

class ScheduleNowFeedList extends StatelessWidget {
  final AnimeScheduleNowModel animeScheduleNow;

  const ScheduleNowFeedList(this.animeScheduleNow, {super.key});

  @override
  Widget build(BuildContext context) => FeedCategoryItem(
    title: 'Расписание релизов',
    subtitle: 'Список релизов, над которыми команда трудится прямо сейчас',
    onTap: ScheduleScope.scheduleNowWMOf(context).openSchedulesWeek,
    child: _HorizontalListLayout(
      itemBuilder: (context, index) {
        final value = animeScheduleNow.today[index];
        return AnimeScheduleGridItem(
          key: ValueKey(value.release.alias),
          animeSchedule: value,
        );
      },
      itemCount: animeScheduleNow.today.length,
    ),
  );
}

class _HorizontalListLayout extends StatelessWidget {
  final NullableIndexedWidgetBuilder itemBuilder;
  final int itemCount;

  const _HorizontalListLayout({
    required this.itemBuilder,
    required this.itemCount,
  });

  @override
  Widget build(BuildContext context) => ListView.separated(
    scrollDirection: Axis.horizontal,
    padding: context.spacingH,
    itemCount: itemCount,
    itemBuilder: (context, index) {
      final child = itemBuilder(context, index);
      return SizedBox(width: 180, child: child);
    },
    separatorBuilder: (context, index) =>
        const SizedBox(width: FeedCategoryItem.hPadding),
  );
}
