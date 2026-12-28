import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/feed/feed.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/common/common.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/scope/scope.dart';
import 'package:flutter/widgets.dart';

class FranchisesRandomFeedList extends StatelessWidget {
  final AnimeFranchisesModel animeFranchises;

  const FranchisesRandomFeedList(this.animeFranchises, {super.key});

  @override
  Widget build(BuildContext context) => FeedCategoryItem(
    title: 'Франшизы',
    subtitle: 'Самые интересные и захватывающие франшизы в любимой озвучке',
    onTap: FranchisesScope.franchisesRandomWMOf(context).openAllFranchises,
    child: _HorizontalListLayout(
      itemCount: animeFranchises.franchises.length,
      itemBuilder: (context, index) {
        final animeFranchise = animeFranchises.franchises[index];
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
