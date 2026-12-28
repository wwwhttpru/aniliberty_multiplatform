import 'package:aniliberty_multiplatform/src/common/widget/first_page.dart';
import 'package:aniliberty_multiplatform/src/common/widget/previous_pages.dart';
import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/genres/router/genres_route.dart';
import 'package:aniliberty_multiplatform/src/features/genres/widget/consumer/consumer.dart';
import 'package:aniliberty_multiplatform/src/features/genres/widget/scope/scope.dart';
import 'package:aniliberty_multiplatform/src/features/genres/widget/widget_model/genre_releases_wm.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:material_ui/material_ui.dart';

class GenreReleasesScreen extends StatefulWidget {
  final int genreId;

  const GenreReleasesScreen({required this.genreId, super.key});

  @override
  State<GenreReleasesScreen> createState() => _GenreReleasesScreenState();
}

class _GenreReleasesScreenState extends State<GenreReleasesScreen> {
  /// {@macro genre_releases_wm}
  late final IGenreReleasesWM _genreReleasesWM;

  /// Scroll controller.
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _genreReleasesWM = GenreReleasesScope.genreReleasesWMOf(
      context,
      listen: false,
    );
    _scrollController = ScrollController()..addListener(_onScroll);

    _genreReleasesWM.onScrollList();
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GenreReleasesStateBuilder(
    builder: (context, state, _) {
      final genre = state.release
          .expand((release) => release.genres ?? const <AnimeGenreModel>[])
          .where((genre) => genre.id == widget.genreId)
          .firstOrNull;
      return Scaffold(
        appBar: AppBar(title: Text(genre?.name ?? 'Релизы жанра')),
        body: CustomScrollView(
          scrollCacheExtent: const ScrollCacheExtent.pixels(1000),
          controller: _scrollController,
          slivers: [
            if (state.firstPage > 1)
              SliverToBoxAdapter(
                child: PreviousPages(
                  firstPage: state.firstPage,
                  onFirst: () =>
                      goToFirstPage(context, const GenresRoute().genreReleases),
                  onPrevious: state.release.isEmpty
                      ? null
                      : () => _genreReleasesWM.onScrollList(previous: true),
                  busy: state.isProgress,
                  loading: state.isLoadingPrevious,
                  failed: state.previousFailed,
                ),
              ),
            if (state.release.isNotEmpty)
              SliverPadding(
                padding: context.spacingH,
                sliver: _ListLayout(animeReleases: state.release),
              ),
            if (state.isError && state.release.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorLayout(onTap: _genreReleasesWM.onScrollList),
              )
            else if (state.isSuccess && state.release.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text(
                    state.firstPage > 1
                        ? 'На этой странице нет релизов'
                        : 'В этом жанре пока нет релизов',
                  ),
                ),
              )
            else if ((state.isProgress && !state.isLoadingPrevious) ||
                state.isIdle)
              const SliverToBoxAdapter(child: ProgressLayout())
            else if (!state.isProgress && !state.pagination.isEndOfPage)
              SliverToBoxAdapter(
                child: Center(
                  child: TextButton(
                    onPressed: _genreReleasesWM.onScrollList,
                    child: Text(
                      state.isError && !state.previousFailed
                          ? 'Повторить загрузку'
                          : 'Показать ещё',
                    ),
                  ),
                ),
              ),
            SliverPadding(
              padding: context.spacingAll.copyWith(top: 16),
              sliver: const SliverToBoxAdapter(),
            ),
          ],
        ),
      );
    },
  );

  void _onScroll() {
    if (!_isBottom) return;
    final state = GenreReleasesScope.genreReleasesSMOf(
      context,
      listen: false,
    ).state;
    if (state.isSuccess) _genreReleasesWM.onScrollList();
  }

  bool get _isBottom {
    if (!_scrollController.hasClients) return false;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.offset;
    return currentScroll >= (maxScroll * 0.9);
  }
}

class _ListLayout extends StatelessWidget {
  final List<AnimeReleaseModel> animeReleases;

  const _ListLayout({
    required this.animeReleases,
  });

  @override
  Widget build(BuildContext context) => SliverGrid.builder(
    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 200,
      childAspectRatio: 9 / 16,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
    ),
    itemBuilder: (context, index) {
      final value = animeReleases.elementAtOrNull(index);
      if (value == null) return null;
      return ReleaseGridItem(key: ValueKey(value.id), animeRelease: value);
    },
    itemCount: animeReleases.length,
  );
}
