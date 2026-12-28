import 'package:aniliberty_multiplatform/src/common/widget/first_page.dart';
import 'package:aniliberty_multiplatform/src/common/widget/previous_pages.dart';
import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/domain/entity/franchise_filter.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/router/franchises_route.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/common/common.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/consumer/consumer.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/scope/scope.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/widget_model/widget_model.dart';
import 'package:aniliberty_multiplatform/src/features/search/widget/local_search_field.dart';
import 'package:material_ui/material_ui.dart';

class FranchisesAllScreen extends StatefulWidget {
  final int firstPage;
  const FranchisesAllScreen({this.firstPage = 1, super.key});

  @override
  State<FranchisesAllScreen> createState() => _FranchisesAllScreenState();
}

class _FranchisesAllScreenState extends State<FranchisesAllScreen> {
  late final IFranchisesAllWM _franchisesAllWM;

  @override
  void initState() {
    super.initState();
    _franchisesAllWM = FranchisesScope.franchisesAllWMOf(
      context,
      listen: false,
    );

    _franchisesAllWM.read();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Франшизы')),
    body: FranchisesAllStateBuilder(
      builder: (context, state, _) => AnimateSwitchLayout(
        child: state.map<Widget>(
          idle: (_) => const ProgressLayout(),
          progress: (_) => const ProgressLayout(),
          success: (success) => _SuccessLayout(
            success.animeFranchises,
            firstPage: widget.firstPage,
          ),
          error: (_) => Column(
            children: [
              PreviousPages(
                firstPage: widget.firstPage,
                onFirst: _retryFromStart,
              ),
              Expanded(child: ErrorLayout(onTap: _franchisesAllWM.read)),
            ],
          ),
        ),
      ),
    ),
  );

  void _retryFromStart() {
    goToFirstPage(context, const FranchisesRoute().franchises);
    _franchisesAllWM.read();
  }
}

class _SuccessLayout extends StatefulWidget {
  final AnimeFranchisesModel animeFranchises;

  final int firstPage;
  const _SuccessLayout(this.animeFranchises, {required this.firstPage});

  @override
  State<_SuccessLayout> createState() => _SuccessLayoutState();
}

class _SuccessLayoutState extends State<_SuccessLayout> {
  // /anime/franchises paginates locally after filtering and sorting.
  static const _pageSize = 10;
  late int _firstPage = widget.firstPage;
  late int _lastPage = widget.firstPage;
  String _query = '';
  FranchiseSort _sort = FranchiseSort.parts;
  FranchiseParts? _parts;
  FranchisePeriod? _period;
  bool _ongoing = false;

  @override
  void didUpdateWidget(_SuccessLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.firstPage != widget.firstPage) {
      _firstPage = widget.firstPage;
      _lastPage = widget.firstPage;
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.animeFranchises.franchises;
    final year = DateTime.now().year;
    final filtered = FranchiseFilter(
      query: _query,
      sort: _sort,
      parts: _parts,
      period: _period,
      ongoingSince: _ongoing ? year : null,
    ).apply(all);
    final offset = (_firstPage - 1) * _pageSize;
    final visible = filtered
        .skip(offset)
        .take((_lastPage - _firstPage + 1) * _pageSize)
        .toList(growable: false);
    final remaining = filtered.length - _lastPage * _pageSize;
    return CustomScrollView(
      scrollCacheExtent: const ScrollCacheExtent.pixels(1000),
      slivers: [
        SliverPadding(
          padding: context.spacingAll,
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                LocalSearchField(hint: 'Поиск франшизы', onChanged: _onSearch),
                DropdownButton<FranchiseSort>(
                  value: _sort,
                  isExpanded: true,
                  items: [
                    for (final sort in FranchiseSort.values)
                      DropdownMenuItem(value: sort, child: Text(sort.label)),
                  ],
                  onChanged: _onSort,
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final parts in FranchiseParts.values)
                      FilterChip(
                        selected: _parts == parts,
                        onSelected: (selected) =>
                            _selectParts(parts, selected: selected),
                        label: Text(
                          '${parts.label} · ${all.where((item) => parts.matches(item.totalReleases)).length}',
                        ),
                      ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final period in FranchisePeriod.values)
                      FilterChip(
                        selected: _period == period,
                        onSelected: (selected) =>
                            _selectPeriod(period, selected: selected),
                        label: Text(
                          '${period.label} · ${all.where((item) => period.matches(item.firstYear)).length}',
                        ),
                      ),
                    FilterChip(
                      selected: _ongoing,
                      onSelected: _toggleOngoing,
                      label: Text(
                        'Продолжается · ${all.where((item) => item.lastYear >= year).length}',
                      ),
                    ),
                  ],
                ),
                Text(
                  'Найдено: ${filtered.length}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
        ),
        if (_firstPage > 1)
          SliverToBoxAdapter(
            child: PreviousPages(
              firstPage: _firstPage,
              onFirst: _showFirst,
              onPrevious: visible.isEmpty ? null : _showPrevious,
            ),
          ),
        if (visible.isEmpty)
          SliverToBoxAdapter(
            child: Center(
              child: Text(
                _firstPage > 1
                    ? 'На этой странице нет франшиз'
                    : 'Франшизы не найдены',
              ),
            ),
          )
        else
          SliverPadding(
            padding: context.spacingH,
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 420,
                mainAxisExtent:
                    80 + MediaQuery.textScalerOf(context).scale(150),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              itemBuilder: (context, index) {
                final item = visible.elementAtOrNull(index);
                if (item == null) return null;
                return FranchiseCardItem(
                  key: ValueKey(item.id),
                  animeFranchise: item,
                );
              },
              itemCount: visible.length,
            ),
          ),
        if (remaining > 0)
          SliverToBoxAdapter(
            child: Center(
              child: TextButton(
                onPressed: _showMore,
                child: Text('Показать ещё ${remaining.clamp(1, _pageSize)}'),
              ),
            ),
          ),
        SliverPadding(
          padding: context.spacingAll.copyWith(top: 16),
          sliver: const SliverToBoxAdapter(),
        ),
      ],
    );
  }

  void _showMore() => setState(() => _lastPage++);

  void _showPrevious() => setState(() => _firstPage--);

  void _showFirst() =>
      goToFirstPage(context, const FranchisesRoute().franchises);

  void _filter(VoidCallback apply) {
    setState(() {
      apply();
      _firstPage = 1;
      _lastPage = 1;
    });
    if (widget.firstPage > 1) _showFirst();
  }

  void _onSearch(String value) => _filter(() => _query = value);

  void _onSort(FranchiseSort? sort) {
    if (sort != null) _filter(() => _sort = sort);
  }

  void _selectParts(FranchiseParts parts, {required bool selected}) =>
      _filter(() => _parts = selected ? parts : null);

  void _selectPeriod(FranchisePeriod period, {required bool selected}) =>
      _filter(() => _period = selected ? period : null);

  void _toggleOngoing(bool selected) => _filter(() => _ongoing = selected);
}

extension on FranchiseSort {
  String get label => switch (this) {
    FranchiseSort.parts => 'По числу частей',
    FranchiseSort.name => 'По алфавиту',
    FranchiseSort.newest => 'По свежести',
    FranchiseSort.duration => 'По длительности',
  };
}

extension on FranchiseParts {
  String get label => switch (this) {
    FranchiseParts.two => '2 части',
    FranchiseParts.few => '3–5 частей',
    FranchiseParts.many => '6 и больше',
  };
}

extension on FranchisePeriod {
  String get label => switch (this) {
    FranchisePeriod.recent => '2020-е',
    FranchisePeriod.previous => '2010-е',
    FranchisePeriod.older => 'До 2010',
  };
}
