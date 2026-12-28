import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/release/domain/repository/repository.dart';
import 'package:aniliberty_multiplatform/src/features/release/domain/state/state.dart';
import 'package:yx_state/yx_state.dart';

class ReleasesSM extends StateManager<ReleasesState> {
  final IReleaseRepository _repository;
  final int _initialPage;

  ReleasesSM({
    required this._repository,
    int initialPage = 1,
  }) : assert(initialPage > 0),
       _initialPage = initialPage,
       super(const ReleasesState.idle());

  bool _pending = false;

  /// Loads a page without discarding earlier pages on failure.
  Future<void> readLatest(int limit, {bool previousPage = false}) async {
    if (_pending || isClosed) return;
    final previous = state.mapOrNull(success: (value) => value);
    final pagination = previous?.pagination;
    final firstPage = previous?.firstPage ?? _initialPage;
    if (previousPage) {
      if (firstPage == 1 ||
          previous == null ||
          previous.releases.releases.isEmpty) {
        return;
      }
    } else if (pagination != null && pagination.isEndOfPage) {
      return;
    }
    final target = previousPage
        ? firstPage - 1
        : pagination?.nextPage ?? _initialPage;

    _pending = true;
    try {
      await handle((emit) async {
        emit(
          previous?.copyWith(
                loadingMore: true,
                failedToLoadMore: false,
                requestingPrevious: previousPage,
              ) ??
              const ReleasesState.progress(),
        );
        try {
          final page = await _repository.latest(
            page: target,
            limit: limit,
          );
          // Records can shift between pages as new episodes arrive.
          final byId = {
            if (!previousPage && previous != null)
              for (final item in previous.releases.releases) item.id: item,
            for (final item in page.data) item.id: item,
            if (previousPage && previous != null)
              for (final item in previous.releases.releases) item.id: item,
          };
          emit(
            ReleasesState.success(
              releases: AnimeReleasesModel(releases: byId.values.toList()),
              firstPage: previousPage ? target : firstPage,
              pagination: previousPage ? pagination : page.meta.pagination,
            ),
          );
        } on Exception catch (error, stackTrace) {
          emit(
            previous?.copyWith(
                  failedToLoadMore: true,
                  requestingPrevious: previousPage,
                ) ??
                const ReleasesState.error(),
          );
          addError(error, stackTrace);
        }
      });
    } finally {
      _pending = false;
    }
  }

  Future<void> readRandom(int limit) => handle((emit) async {
    emit(const ReleasesState.progress());
    try {
      final releases = await _repository.random(
        limit: limit,
      );

      emit(ReleasesState.success(releases: releases));
    } on Exception catch (error, sk) {
      emit(const ReleasesState.error());
      addError(error, sk);
    }
  });
}
