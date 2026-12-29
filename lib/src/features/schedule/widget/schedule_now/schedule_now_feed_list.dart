import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/feed/feed.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/widget/common/common.dart';
import 'package:flutter/widgets.dart';

class ScheduleNowFeedList
    extends FeedSection<ScheduleNowState, AnimeScheduleNowModel> {
  final ScheduleContainerOutputScope _scope;

  const ScheduleNowFeedList(this._scope, {super.key});

  @override
  ScheduleNowSM get source => _scope.scheduleNowSM;

  @override
  void read() => _scope.scheduleNowWM.read();

  @override
  bool hasError(ScheduleNowState state) => state.isError;

  @override
  AnimeScheduleNowModel? dataOf(ScheduleNowState state) =>
      state.mapOrNull(success: (value) => value.animeScheduleNow);

  @override
  Widget buildContent(
    BuildContext context,
    AnimeScheduleNowModel animeScheduleNow,
  ) => FeedCategoryItem(
    title: 'Расписание релизов',
    subtitle: 'Список релизов, над которыми команда трудится прямо сейчас',
    onTap: _scope.scheduleNowWM.openSchedulesWeek,
    child: _HorizontalListLayout(
      itemBuilder: (context, index) {
        final value = animeScheduleNow.today.elementAtOrNull(index);
        if (value == null) {
          return const SizedBox.shrink();
        }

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
