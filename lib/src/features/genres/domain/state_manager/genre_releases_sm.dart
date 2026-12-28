import 'package:aniliberty_multiplatform/src/features/genres/domain/repository/genres_repository.dart';
import 'package:aniliberty_multiplatform/src/features/genres/domain/state/genre_releases_state.dart';
import 'package:yx_state/yx_state.dart';

/// {@template genre_releases_sm}
/// Loads releases for a single genre, one page at a time.
/// {@endtemplate}
class GenreReleasesSM extends StateManager<GenreReleasesState> {
  final int _genreId;
  final IGenresRepository _repository;

  Future<void>? _pendingPage;

  GenreReleasesSM({
    required this._genreId,
    required this._repository,
  }) : super(const GenreReleasesState.idle());

  /// A failed request restores the last successful page for the next retry.
  Future<void> onPagination() =>
      _pendingPage ??= handle(_loadPage).whenComplete(() {
        _pendingPage = null;
      });

  Future<void> _loadPage(Emitter<GenreReleasesState> emit) async {
    final previousPagination = state.pagination;
    if (previousPagination.isEndOfPage) return;

    final nextPage = previousPagination.nextPage;
    final releases = state.release;
    emit(
      GenreReleasesState.progress(
        release: releases,
        pagination: previousPagination.copyWith(currentPage: nextPage),
      ),
    );

    try {
      final result = await _repository.readReleasesByGenreIdFromNetwork(
        genreId: _genreId,
        page: nextPage,
        limit: 15,
      );
      if (emit.isDone) return;

      final seen = releases.map((release) => release.id).toSet();
      emit(
        GenreReleasesState.success(
          release: [
            ...releases,
            ...result.data.where((release) => seen.add(release.id)),
          ],
          pagination: result.meta.pagination,
        ),
      );
    } on Object {
      if (emit.isDone) return;
      emit(
        GenreReleasesState.error(
          release: releases,
          pagination: previousPagination,
        ),
      );
      // Let yx_state report the original error and stack trace.
      rethrow;
    }
  }
}
