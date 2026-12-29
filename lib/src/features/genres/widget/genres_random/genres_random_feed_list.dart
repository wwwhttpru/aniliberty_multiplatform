import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/feed/feed.dart';
import 'package:aniliberty_multiplatform/src/features/genres/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/genres/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/genres/widget/common/genre_grid_item.dart';
import 'package:flutter/widgets.dart';

class GenresRandomFeedList extends FeedSection<GenresState, AnimeGenresModel> {
  final GenresContainerOutputScope _scope;

  const GenresRandomFeedList(this._scope, {super.key});

  @override
  GenresSM get source => _scope.genresRandomSM;

  @override
  void read() => _scope.genresRandomWM.read();

  @override
  bool hasError(GenresState state) => state.isError;

  @override
  AnimeGenresModel? dataOf(GenresState state) =>
      state.mapOrNull(success: (value) => value.animeGenres);

  @override
  Widget buildContent(BuildContext context, AnimeGenresModel animeGenres) =>
      FeedCategoryItem(
        title: 'Жанры',
        subtitle: 'Список жанров на любой вкус и цвет',
        onTap: _scope.genresRandomWM.openGenres,
        child: _HorizontalListLayout(
          itemBuilder: (context, index) {
            final value = animeGenres.genres.elementAtOrNull(index);
            if (value == null) {
              return const SizedBox.shrink();
            }

            return GenreGridItem(
              key: ValueKey(value.id),
              animeGenre: value,
              onTap: () => _openGenre(value.id),
            );
          },
          itemCount: animeGenres.genres.length,
        ),
      );

  void _openGenre(int genreId) => _scope.genresRandomWM.openGenre(genreId);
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
