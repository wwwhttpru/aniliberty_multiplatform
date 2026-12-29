import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/feed/feed.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/common/common.dart';
import 'package:flutter/widgets.dart';

class FranchisesRandomFeedList
    extends FeedSection<FranchisesState, AnimeFranchisesModel> {
  final FranchisesContainerOutputScope _scope;

  const FranchisesRandomFeedList(this._scope, {super.key});

  @override
  FranchisesSM get source => _scope.franchisesRandomSM;

  @override
  void read() => _scope.franchisesRandomWM.read();

  @override
  bool hasError(FranchisesState state) => state.isError;

  @override
  AnimeFranchisesModel? dataOf(FranchisesState state) =>
      state.mapOrNull(success: (value) => value.animeFranchises);

  @override
  Widget buildContent(
    BuildContext context,
    AnimeFranchisesModel animeFranchises,
  ) => FeedCategoryItem(
    title: 'Франшизы',
    subtitle: 'Самые интересные и захватывающие франшизы в любимой озвучке',
    onTap: _scope.franchisesRandomWM.openAllFranchises,
    child: _HorizontalListLayout(
      itemCount: animeFranchises.franchises.length,
      itemBuilder: (context, index) {
        final animeFranchise = animeFranchises.franchises.elementAtOrNull(
          index,
        );
        if (animeFranchise == null) {
          return const SizedBox.shrink();
        }

        return FranchiseCardItem(animeFranchise: animeFranchise);
      },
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
      return SizedBox(width: 420, child: child);
    },
    separatorBuilder: (context, index) =>
        const SizedBox(width: FeedCategoryItem.hPadding),
  );
}
