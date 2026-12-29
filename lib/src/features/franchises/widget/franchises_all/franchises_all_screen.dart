import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/common/common.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/consumer/consumer.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/scope/scope.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/widget_model/widget_model.dart';
import 'package:aniliberty_multiplatform/src/features/search/widget/local_search_field.dart';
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
  late final ValueNotifier<List<AnimeFranchiseModel>> _visibleFranchises;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _visibleFranchises = ValueNotifier(widget.animeFranchises.franchises);
  }

  @override
  void didUpdateWidget(covariant _SuccessLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.animeFranchises, widget.animeFranchises)) {
      _updateVisibleFranchises();
    }
  }

  @override
  void dispose() {
    _visibleFranchises.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomScrollView(
    scrollCacheExtent: const ScrollCacheExtent.pixels(1000),
    slivers: [
      SliverPadding(
        padding: context.spacingAll.copyWith(bottom: 16),
        sliver: const SliverToBoxAdapter(child: BackButtonLayout()),
      ),
      SliverPadding(
        padding: context.spacingH.copyWith(bottom: 16),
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
        padding: context.spacingH.copyWith(bottom: 16),
        sliver: SliverToBoxAdapter(
          child: LocalSearchField(
            hint: 'Поиск франшизы',
            onChanged: _onSearchChanged,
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

            return _FranchiseGrid(franchises);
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

  void _updateVisibleFranchises() {
    final franchises = widget.animeFranchises.franchises;
    if (_query.isEmpty) {
      _visibleFranchises.value = franchises;
      return;
    }

    _visibleFranchises.value = franchises
        .where(
          (franchise) =>
              franchise.name.toLowerCase().contains(_query) ||
              franchise.nameEnglish.toLowerCase().contains(_query),
        )
        .toList(growable: false);
  }
}

class _FranchiseGrid extends StatelessWidget {
  final List<AnimeFranchiseModel> franchises;

  const _FranchiseGrid(this.franchises);

  @override
  Widget build(BuildContext context) => SliverGrid.builder(
    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 420,
      childAspectRatio: 420 / 200, // 420 - width, 200 - height
      mainAxisExtent: 200,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
    ),
    itemBuilder: (context, index) {
      final animeFranchise = franchises.elementAtOrNull(index);
      if (animeFranchise == null) {
        return null;
      }

      return FranchiseCardItem(
        key: ValueKey(animeFranchise.id),
        animeFranchise: animeFranchise,
      );
    },
    itemCount: franchises.length,
  );
}
