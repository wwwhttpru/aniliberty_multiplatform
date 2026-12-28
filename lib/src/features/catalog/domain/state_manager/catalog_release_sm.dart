import 'dart:math' as math;

import 'package:aniliberty_multiplatform/src/features/catalog/domain/entity/catalog_filter_entity.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/domain/repository/catalog_repository.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/domain/state/catalog_release_state.dart';
import 'package:yx_state/yx_state.dart';
import 'package:yx_state_transformers/yx_state_transformers.dart';

/// Loads a contiguous range of catalog pages in either direction.
class CatalogReleaseSM extends StateManager<CatalogReleaseState> {
  static const _pageSize = 30;

  final ICatalogRepository _repository;

  // StateManager queues commands asynchronously. Guard the gap before the
  // progress state is emitted so two taps cannot request the same page twice.
  bool _queued = false;

  CatalogReleaseSM({required this._repository})
    : super(const CatalogReleaseState.idle(), handler: restartable());

  /// Retry the requested starting page if its first load failed.
  Future<void> onPagination(CatalogFilterEntity filter) async {
    if (_queued || state.isProgress || state.pagination.isEndOfPage) return;
    final page = state.pagination.isInitial
        ? state.firstPage
        : state.pagination.nextPage;
    await _load(filter, state, page);
  }

  /// Prepend the preceding page. If a link is beyond the current catalog,
  /// jump directly to the last available page instead of fetching empty ones.
  Future<void> onPrevious(CatalogFilterEntity filter) async {
    if (_queued || state.isProgress || !state.hasPrevious) return;
    final page = math.min(state.firstPage - 1, state.pagination.totalPages);
    await _load(filter, state, page, prepend: true);
  }

  /// A new filter or explicit page supersedes even an in-flight page request.
  Future<void> onRefresh(
    CatalogFilterEntity filter, {
    int firstPage = 1,
  }) {
    final page = math.max(1, firstPage);
    return _load(filter, CatalogReleaseState.idle(firstPage: page), page);
  }

  Future<void> _load(
    CatalogFilterEntity filter,
    CatalogReleaseState previous,
    int page, {
    bool prepend = false,
  }) {
    _queued = true;
    return handle((emit) async {
      _queued = false;
      final pagination = previous.pagination;
      final releases = previous.release;
      final firstPage = previous.firstPage;
      emit(
        CatalogReleaseState.progress(
          firstPage: firstPage,
          requestingPrevious: prepend,
          release: releases,
          pagination: pagination,
        ),
      );
      try {
        final result = await _repository.readReleasesFromNetwork(
          query: filter.toQuery(page, _pageSize),
        );
        if (emit.isDone) return;

        // A live catalog can move a release across page boundaries.
        final known = releases.map((item) => item.id).toSet();
        final added = result.data.where((item) => known.add(item.id));
        final updated = result.meta.pagination;
        emit(
          CatalogReleaseState.success(
            firstPage: prepend || pagination.isInitial
                ? updated.currentPage
                : firstPage,
            release: prepend
                ? [...added, ...releases]
                : [...releases, ...added],
            pagination: prepend && releases.isNotEmpty ? pagination : updated,
          ),
        );
      } on Exception catch (error, stackTrace) {
        if (emit.isDone) return;
        emit(
          pagination.isInitial
              ? CatalogReleaseState.fatalError(firstPage: firstPage)
              : CatalogReleaseState.error(
                  firstPage: firstPage,
                  requestingPrevious: prepend,
                  release: releases,
                  pagination: pagination,
                ),
        );
        addError(error, stackTrace);
      }
    });
  }
}
