import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/feed/feed.dart';
import 'package:aniliberty_multiplatform/src/features/genres/widget/common/genre_grid_item.dart';
import 'package:aniliberty_multiplatform/src/features/genres/widget/scope/scope.dart';
import 'package:flutter/widgets.dart';

class GenresRandomFeedList extends StatelessWidget {
  final AnimeGenresModel animeGenres;

  const GenresRandomFeedList(this.animeGenres, {super.key});

  @override
  Widget build(BuildContext context) => FeedCategoryItem(
    title: 'Жанры',
    subtitle: 'Список жанров на любой вкус и цвет',
    onTap: GenresScope.genresRandomWMOf(context).openGenres,
    child: _HorizontalListLayout(
      itemBuilder: (context, index) {
        final value = animeGenres.genres[index];
        return GenreGridItem(
          key: ValueKey(value.id),
          animeGenre: value,
          onTap: () => _onTap(context, value.id),
        );
      },
      itemCount: animeGenres.genres.length,
    ),
  );

  void _onTap(BuildContext context, int genreId) {
    final wm = GenresScope.genresRandomWMOf(
      context,
      listen: false,
    );

    return wm.openGenre(genreId);
  }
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
    separatorBuilder: (context, index) => const SizedBox(
      width: FeedCategoryItem.hPadding,
    ),
  );
}
