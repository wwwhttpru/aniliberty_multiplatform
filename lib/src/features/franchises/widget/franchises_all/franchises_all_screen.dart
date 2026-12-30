import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/consumer/consumer.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/franchises_all/franchise_list_item.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/scope/scope.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/widget_model/franchise_release_cache.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/widget_model/widget_model.dart';
import 'package:aniliberty_multiplatform/src/features/search/widget/local_search_field.dart';
import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';

class FranchisesAllScreen extends StatefulWidget {
  const FranchisesAllScreen({super.key});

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

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      _franchisesAllWM.read();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: FranchisesAllStateBuilder(
      builder: (context, state, _) => AnimateSwitchLayout(
        child: state.maybeMap<Widget>(
          orElse: () => const ProgressLayout(),
          success: (success) => _SuccessLayout(success.animeFranchises),
          error: (_) => ErrorLayout(onTap: _franchisesAllWM.read),
        ),
      ),
    ),
  );
}

class _SuccessLayout extends StatefulWidget {
  final AnimeFranchisesModel animeFranchises;

  const _SuccessLayout(this.animeFranchises);

  @override
  State<_SuccessLayout> createState() => _SuccessLayoutState();
}

class _SuccessLayoutState extends State<_SuccessLayout> {
  final _sort = ValueNotifier(_FranchiseSort.parts);
  final _visibleFranchises = ValueNotifier<List<AnimeFranchiseModel>>(const []);
  late final FranchiseReleaseCache _releaseCache;
  late List<AnimeFranchiseModel> _sortedFranchises;
  String _query = '';

  @override
  void initState() {
    super.initState();
    final scope = FranchisesScope.containerOf(context, listen: false);
    _releaseCache = FranchiseReleaseCache(scope.repository);
    _applySort();
  }

  @override
  void didUpdateWidget(covariant _SuccessLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.animeFranchises, widget.animeFranchises)) {
      _applySort();
    }
  }

  @override
  void dispose() {
    _sort.dispose();
    _visibleFranchises.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverPadding(
        padding: context.spacingAll.copyWith(bottom: 16),
        sliver: const SliverToBoxAdapter(child: BackButtonLayout()),
      ),
      SliverPadding(
        padding: context.spacingH,
        sliver: SliverToBoxAdapter(
          child: Text(
            'Франшизы',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
      ),
      SliverPadding(
        padding: context.spacingAll,
        sliver: SliverToBoxAdapter(
          child: LocalSearchField(
            hint: 'Поиск франшизы',
            onChanged: _onSearchChanged,
          ),
        ),
      ),
      SliverPadding(
        padding: context.spacingAll.copyWith(top: 0),
        sliver: SliverToBoxAdapter(
          child: ValueListenableBuilder(
            valueListenable: _sort,
            builder: (context, selected, _) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final sort in _FranchiseSort.values)
                  ChoiceChip(
                    label: Text(sort.label),
                    selected: sort == selected,
                    showCheckmark: false,
                    onSelected: (_) => _onSortChanged(sort),
                  ),
              ],
            ),
          ),
        ),
      ),
      SliverPadding(
        padding: context.spacingH,
        sliver: ValueListenableBuilder(
          valueListenable: _visibleFranchises,
          builder: (context, franchises, _) {
            if (franchises.isEmpty) {
              return const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('Франшизы не найдены')),
              );
            }

            return _FranchiseList(franchises, _releaseCache);
          },
        ),
      ),
      SliverPadding(
        padding: context.spacingAll.copyWith(top: 16),
        sliver: const SliverToBoxAdapter(),
      ),
    ],
  );

  void _onSearchChanged(String value) {
    final query = value.trim().toLowerCase();
    if (query == _query) {
      return;
    }

    _query = query;
    _updateVisibleFranchises();
  }

  void _onSortChanged(_FranchiseSort sort) {
    if (sort == _sort.value) {
      return;
    }

    _sort.value = sort;
    _applySort();
  }

  void _applySort() {
    // Search reuses this order until the data or the selected sort changes.
    _sortedFranchises = widget.animeFranchises.franchises.sorted(
      _sort.value.compare,
    );
    _updateVisibleFranchises();
  }

  void _updateVisibleFranchises() {
    if (_query.isEmpty) {
      _visibleFranchises.value = _sortedFranchises;
      return;
    }

    _visibleFranchises.value = _sortedFranchises
        .where(
          (franchise) =>
              franchise.name.toLowerCase().contains(_query) ||
              franchise.nameEnglish.toLowerCase().contains(_query),
        )
        .toList(growable: false);
  }
}

enum _FranchiseSort {
  parts('По числу частей'),
  name('По алфавиту'),
  newest('По свежести'),
  duration('По длительности');

  final String label;

  const _FranchiseSort(this.label);

  int compare(AnimeFranchiseModel a, AnimeFranchiseModel b) {
    final order = switch (this) {
      parts => b.totalReleases.compareTo(a.totalReleases),
      newest => b.lastYear.compareTo(a.lastYear),
      duration => b.totalDurationInSeconds.compareTo(a.totalDurationInSeconds),
      name => 0,
    };

    if (order != 0) {
      return order;
    }

    return _sortKey(a.name).compareTo(_sortKey(b.name));
  }

  // In code point order, ё would follow я.
  String _sortKey(String title) => title.toLowerCase().replaceAll('ё', 'е');
}

class _FranchiseList extends StatelessWidget {
  final List<AnimeFranchiseModel> franchises;
  final FranchiseReleaseCache releaseCache;

  const _FranchiseList(this.franchises, this.releaseCache);

  @override
  Widget build(BuildContext context) => SliverList.separated(
    separatorBuilder: (context, index) => const SizedBox(height: 12),
    itemBuilder: (context, index) {
      final animeFranchise = franchises.elementAtOrNull(index);
      if (animeFranchise == null) {
        return null;
      }

      return FranchiseListItem(
        key: ValueKey(animeFranchise.id),
        animeFranchise: animeFranchise,
        releaseCache: releaseCache,
      );
    },
    itemCount: franchises.length,
  );
}
