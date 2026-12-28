import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/feed/feed.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/widget/common/common.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/widget/consumer/consumer.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/widget/scope/scope.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/widget/widget_model/widget_model.dart';
import 'package:material_ui/material_ui.dart';

class ScheduleNowFeedList extends StatefulWidget {
  const ScheduleNowFeedList({super.key});

  @override
  State<ScheduleNowFeedList> createState() => _ScheduleNowFeedListState();
}

class _ScheduleNowFeedListState extends State<ScheduleNowFeedList> {
  late final IScheduleNowWM _scheduleNowWM;

  @override
  void initState() {
    super.initState();
    _scheduleNowWM = ScheduleScope.scheduleNowWMOf(context, listen: false);

    _scheduleNowWM.read();
  }

  @override
  Widget build(BuildContext context) => FeedCategoryItem(
    title: 'Расписание релизов',
    subtitle: 'Список релизов, над которыми команда трудится прямо сейчас',
    onTap: _scheduleNowWM.openSchedulesWeek,
    child: ScheduleNowStateBuilder(
      builder: (context, state, _) => AnimateSwitchLayout(
        child: state.map<Widget>(
          idle: (_) => const ProgressLayout(),
          progress: (_) => const ProgressLayout(),
          success: (success) => _SuccessLayout(success.animeScheduleNow),
          error: (_) => ErrorLayout(onTap: _scheduleNowWM.read),
        ),
      ),
    ),
  );
}

class _SuccessLayout extends StatelessWidget {
  final AnimeScheduleNowModel animeScheduleNow;

  const _SuccessLayout(this.animeScheduleNow);

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    initialIndex: 1,
    child: Column(
      children: [
        TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.center,
          labelPadding: const EdgeInsets.symmetric(horizontal: 10),
          tabs: [
            Tab(text: 'Вчера ${animeScheduleNow.yesterday.length}'),
            Tab(text: 'Сегодня ${animeScheduleNow.today.length}'),
            Tab(text: 'Завтра ${animeScheduleNow.tomorrow.length}'),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: TabBarView(
            children: [
              _DayList(animeScheduleNow.yesterday),
              _DayList(animeScheduleNow.today),
              _DayList(animeScheduleNow.tomorrow),
            ],
          ),
        ),
      ],
    ),
  );
}

class _DayList extends StatelessWidget {
  final List<AnimeScheduleModel> schedules;

  const _DayList(this.schedules);

  @override
  Widget build(BuildContext context) {
    if (schedules.isEmpty) {
      return const Center(child: Text('На этот день релизов нет'));
    }
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: context.spacingH,
      itemCount: schedules.length,
      itemBuilder: (context, index) {
        final value = schedules.elementAtOrNull(index);
        if (value == null) return null;
        return SizedBox(
          width: 180,
          child: AnimeScheduleGridItem(
            key: ValueKey(value.release.alias),
            animeSchedule: value,
          ),
        );
      },
      separatorBuilder: (context, index) =>
          const SizedBox(width: FeedCategoryItem.hPadding),
    );
  }
}
