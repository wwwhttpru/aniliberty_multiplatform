import 'package:aniliberty_multiplatform/src/features/genres/domain/repository/genres_repository.dart';
import 'package:aniliberty_multiplatform/src/features/genres/domain/state/genre_releases_state.dart';
import 'package:yx_state/yx_state.dart';
import 'package:yx_state_transformers/yx_state_transformers.dart';

/// {@template genre_releases_sm}
/// Loads contiguous pages for a genre, starting at the linked page.
/// [GenreReleasesState.pagination] always describes the last visible page.
/// {@endtemplate}
class GenreReleasesSM extends StateManager<GenreReleasesState> {
  final int _genreId;
  final IGenresRepository _repository;

  GenreReleasesSM({
    required this._genreId,
    required this._repository,
    int firstPage = 1,
  }) : super(
         GenreReleasesState.idle(firstPage: firstPage),
         handler: droppable(),
       );

  /// A failed request leaves both boundaries unchanged for retries.
  Future<void> onPagination({bool previous = false}) async {
    final before = state;
    final pagination = before.pagination;
    if (before.isProgress) return;
    if (previous && (before.firstPage <= 1 || before.release.isEmpty)) return;
    if (!previous && pagination.isEndOfPage) return;
    final page = previous
        ? before.firstPage - 1
        : pagination.isInitial
        ? before.firstPage
        : pagination.nextPage;

    await handle((emit) async {
      // Multiple scroll events can request the same page before progress emits.
      if (!identical(state, before)) return;
      emit(
        GenreReleasesState.progress(
          firstPage: before.firstPage,
          requestingPrevious: previous,
          release: before.release,
          pagination: pagination,
        ),
      );
      try {
        final result = await _repository.readReleasesByGenreIdFromNetwork(
          genreId: _genreId,
          page: page,
          // Match /anime/genres/{id}/releases?page=… on the website.
          limit: 18,
        );
        if (emit.isDone) return;
        final items = previous
            ? [...result.data, ...before.release]
            : [...before.release, ...result.data];
        final seen = <int>{};
        emit(
          GenreReleasesState.success(
            firstPage: previous ? page : before.firstPage,
            release: items
                .where((item) => seen.add(item.id))
                .toList(growable: false),
            pagination: previous ? pagination : result.meta.pagination,
          ),
        );
      } on Object catch (error, stackTrace) {
        // A missing response body throws ArgumentError and an invalid field type throws TypeError.
        if (error is! Exception &&
            error is! ArgumentError &&
            error is! TypeError) {
          rethrow;
        }
        if (emit.isDone) return;
        emit(
          GenreReleasesState.error(
            firstPage: before.firstPage,
            requestingPrevious: previous,
            release: before.release,
            pagination: pagination,
          ),
        );
        addError(error, stackTrace);
      }
    });
  }
}
