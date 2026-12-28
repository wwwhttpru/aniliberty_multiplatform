import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/feed/feed.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/common/common.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/scope/scope.dart';
import 'package:flutter/widgets.dart';

class ReleasesLatestFeedList extends StatelessWidget {
  final AnimeReleasesModel animeReleases;

  const ReleasesLatestFeedList(this.animeReleases, {super.key});

  @override
  Widget build(BuildContext context) => FeedCategoryItem(
    title: 'Новые эпизоды',
    subtitle: 'Самые новые и свежие эпизоды в любимой озвучке',
    onTap: ReleasesScope.releasesLatestWMOf(context).openAll,
    child: _HorizontalListLayout(
      itemBuilder: (context, index) {
        final value = animeReleases.releases[index];
        return ReleaseGridItem(key: ValueKey(value.id), animeRelease: value);
      },
      itemCount: animeReleases.releases.length,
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
