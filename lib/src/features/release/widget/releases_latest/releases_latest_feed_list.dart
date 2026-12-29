import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/feed/feed.dart';
import 'package:aniliberty_multiplatform/src/features/release/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/release/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/common/common.dart';
import 'package:flutter/widgets.dart';

class ReleasesLatestFeedList
    extends FeedSection<ReleasesState, AnimeReleasesModel> {
  final ReleasesContainerOutputScope _scope;

  const ReleasesLatestFeedList(this._scope, {super.key});

  @override
  ReleasesSM get source => _scope.releasesLatestSM;

  @override
  void read() => _scope.releasesLatestWM.read();

  @override
  bool hasError(ReleasesState state) => state.isError;

  @override
  AnimeReleasesModel? dataOf(ReleasesState state) =>
      state.mapOrNull(success: (value) => value.releases);

  @override
  Widget buildContent(BuildContext context, AnimeReleasesModel animeReleases) =>
      FeedCategoryItem(
        title: 'Новые эпизоды',
        subtitle: 'Самые новые и свежие эпизоды в любимой озвучке',
        onTap: _scope.releasesLatestWM.openAll,
        child: _HorizontalListLayout(
          itemBuilder: (context, index) {
            final value = animeReleases.releases.elementAtOrNull(index);
            if (value == null) {
              return const SizedBox.shrink();
            }

            return ReleaseGridItem(
              key: ValueKey(value.id),
              animeRelease: value,
            );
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
