import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/features.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/domain/entity/schedule_filter.dart';
import 'package:aniliberty_multiplatform/src/features/search/widget/local_search_field.dart';
import 'package:material_ui/material_ui.dart';

class ScheduleWeekScreen extends StatefulWidget {
  const ScheduleWeekScreen({super.key});

  @override
  State<ScheduleWeekScreen> createState() => _ScheduleWeekScreenState();
}

class _ScheduleWeekScreenState extends State<ScheduleWeekScreen> {
  late final IScheduleWeekWM _scheduleWeekWM;

  @override
  void initState() {
    super.initState();
    _scheduleWeekWM = ScheduleScope.scheduleWeekWMOf(context, listen: false);

    _scheduleWeekWM.read();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Расписание')),
    body: ScheduleWeekStateBuilder(
      builder: (context, state, _) => AnimateSwitchLayout(
        child: state.map<Widget>(
          idle: (_) => const ProgressLayout(),
          progress: (_) => const ProgressLayout(),
          success: (success) => _SuccessLayout(success.animeScheduleWeek),
          error: (_) => ErrorLayout(onTap: _scheduleWeekWM.read),
        ),
      ),
    ),
  );
}

class _SuccessLayout extends StatefulWidget {
  final AnimeSchedulePublishListModel animeScheduleWeek;

  const _SuccessLayout(this.animeScheduleWeek);

  @override
  State<_SuccessLayout> createState() => _SuccessLayoutState();
}

class _SuccessLayoutState extends State<_SuccessLayout> {
  String _query = '';
  int? _day;

  @override
  Widget build(BuildContext context) {
    final matches = widget.animeScheduleWeek.matchingDays(_query);
    return CustomScrollView(
      scrollCacheExtent: const ScrollCacheExtent.pixels(1000),
      slivers: [
        SliverPadding(
          padding: context.spacingAll,
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                const Text('Новые серии выходят в указанный день ±1 день.'),
                LocalSearchField(
                  hint: 'Найти релиз в расписании',
                  onChanged: _onSearch,
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final match in matches)
                      FilterChip(
                        label: Text(
                          '${match.publishDay.description} · ${match.schedules.length}',
                        ),
                        selected: _day == match.publishDay.value,
                        onSelected: (selected) => _selectDay(
                          match.publishDay.value,
                          selected: selected,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (matches.isEmpty)
          const SliverToBoxAdapter(
            child: Center(child: Text('Релизы не найдены')),
          ),
        for (final match in matches)
          if (_day == null || _day == match.publishDay.value)
            _PublishLayout(
              key: ValueKey(match.publishDay.value),
              publish: match,
            ),
      ],
    );
  }

  void _selectDay(int day, {required bool selected}) =>
      setState(() => _day = selected ? day : null);

  void _onSearch(String value) {
    setState(() {
      _query = value;
      _day = null;
    });
  }
}

class _PublishLayout extends StatelessWidget {
  final AnimeSchedulePublishModel publish;

  const _PublishLayout({required this.publish, super.key});

  @override
  Widget build(BuildContext context) => SliverMainAxisGroup(
    slivers: [
      SliverPadding(
        padding: context.spacingH,
        sliver: SliverToBoxAdapter(
          child: Text(
            publish.publishDay.description,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
      ),
      SliverPadding(
        padding: context.spacingH.copyWith(top: 16, bottom: 16),
        sliver: SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 200,
            childAspectRatio: 9 / 16,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
          ),
          itemBuilder: (context, index) {
            final item = publish.schedules.elementAtOrNull(index);
            if (item == null) return null;
            return AnimeScheduleGridItem(
              key: ValueKey(item.release.alias),
              animeSchedule: item,
            );
          },
          itemCount: publish.schedules.length,
        ),
      ),
    ],
  );
}
