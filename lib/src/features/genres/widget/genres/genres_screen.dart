import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/genres/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/genres/widget/common/genre_grid_item.dart';
import 'package:aniliberty_multiplatform/src/features/genres/widget/common/genre_grid_progress_item.dart';
import 'package:aniliberty_multiplatform/src/features/genres/widget/consumer/consumer.dart';
import 'package:aniliberty_multiplatform/src/features/genres/widget/scope/scope.dart';
import 'package:aniliberty_multiplatform/src/features/genres/widget/widget_model/genres_wm.dart';
import 'package:aniliberty_multiplatform/src/features/search/widget/local_search_field.dart';
import 'package:material_ui/material_ui.dart';

class GenresScreen extends StatefulWidget {
  const GenresScreen({super.key});

  @override
  State<GenresScreen> createState() => _GenresScreenState();
}

class _GenresScreenState extends State<GenresScreen> {
  /// {@macro genres_wm}
  late final IGenresWM _genresWM;

  @override
  void initState() {
    super.initState();
    _genresWM = GenresScope.genresWMOf(
      context,
      listen: false,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _genresWM.read();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: BackButton(onPressed: _onClose),
      title: const Text('Жанры'),
    ),
    body: GenresStateBuilder(
      builder: (context, state, _) => AnimateSwitchLayout(
        child: state.maybeMap<Widget>(
          orElse: () => const _ProgressLayout(),
          success: (success) => _SuccessLayout(success.animeGenres),
          error: (_) => ErrorLayout(onTap: _genresWM.read),
        ),
      ),
    ),
  );

  void _onClose() => _genresWM.closeGenres();
}

class _ProgressLayout extends StatelessWidget {
  const _ProgressLayout() : super(key: const Key('genre_grid_progress_layout'));

  @override
  Widget build(BuildContext context) => GridView.builder(
    scrollCacheExtent: const ScrollCacheExtent.pixels(1000),
    padding: context.spacingAll,
    gridDelegate: _GenreGrid.gridDelegate,
    itemBuilder: (context, index) => GenreGridProgressItem(
      key: ValueKey('genre_grid_progress_item_$index'),
    ),
    itemCount: 20,
  );
}

class _SuccessLayout extends StatefulWidget {
  final AnimeGenresModel animeGenres;

  const _SuccessLayout(this.animeGenres);

  @override
  State<_SuccessLayout> createState() => _SuccessLayoutState();
}

class _SuccessLayoutState extends State<_SuccessLayout> {
  late final ValueNotifier<List<AnimeGenreModel>> _visibleGenres;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _visibleGenres = ValueNotifier(widget.animeGenres.genres);
  }

  @override
  void didUpdateWidget(covariant _SuccessLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.animeGenres, widget.animeGenres)) {
      _updateVisibleGenres();
    }
  }

  @override
  void dispose() {
    _visibleGenres.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: context.spacingAll,
        child: LocalSearchField(
          hint: 'Найти жанр',
          onChanged: _onSearchChanged,
        ),
      ),
      Expanded(
        child: ValueListenableBuilder(
          valueListenable: _visibleGenres,
          builder: (context, genres, _) {
            if (genres.isEmpty) {
              return const Center(child: Text('Жанры не найдены'));
            }

            return _GenreGrid(genres, key: ValueKey(_query));
          },
        ),
      ),
    ],
  );

  void _onSearchChanged(String value) {
    final query = value.trim().toLowerCase();
    if (query == _query) {
      return;
    }

    _query = query;
    _updateVisibleGenres();
  }

  void _updateVisibleGenres() {
    final genres = widget.animeGenres.genres;
    if (_query.isEmpty) {
      _visibleGenres.value = genres;
      return;
    }

    _visibleGenres.value = genres
        .where((genre) => genre.name.toLowerCase().contains(_query))
        .toList(growable: false);
  }
}

class _GenreGrid extends StatelessWidget {
  final List<AnimeGenreModel> genres;

  const _GenreGrid(this.genres, {super.key});

  /// Shared grid delegate for the genre grid.
  static const gridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 200,
    childAspectRatio: 9 / 16,
    mainAxisSpacing: 12,
    crossAxisSpacing: 12,
  );

  @override
  Widget build(BuildContext context) => GridView.builder(
    scrollCacheExtent: const ScrollCacheExtent.pixels(1000),
    padding: context.spacingAll.copyWith(top: 0),
    gridDelegate: gridDelegate,
    itemCount: genres.length,
    itemBuilder: (context, index) {
      final genre = genres.elementAtOrNull(index);
      if (genre == null) {
        return null;
      }

      return Material(
        key: ValueKey(genre.id),
        type: MaterialType.transparency,
        child: GenreGridItem(
          animeGenre: genre,
          onTap: () => _openGenre(context, genre.id),
        ),
      );
    },
  );

  void _openGenre(BuildContext context, int genreId) {
    GenresScope.genresWMOf(context, listen: false).openGenre(genreId);
  }
}
