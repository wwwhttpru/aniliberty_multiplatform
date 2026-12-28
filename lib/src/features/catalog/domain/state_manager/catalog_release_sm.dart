import 'package:aniliberty_multiplatform/src/features/catalog/domain/entity/catalog_filter_entity.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/domain/repository/catalog_repository.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/domain/state/catalog_release_state.dart';
import 'package:yx_state/yx_state.dart';
import 'package:yx_state_transformers/yx_state_transformers.dart';

/// {@template catalog_release_sm}
/// State manager for catalog releases feature.
///
/// Manages the catalog releases state and handles releases loading operations with pagination.
/// {@endtemplate}
class CatalogReleaseSM extends StateManager<CatalogReleaseState> {
  /// {@macro i_catalog_repository}
  final ICatalogRepository _repository;

  static const _pageSize = 30;

  // A scroll event can arrive before handle publishes progress.
  bool _queued = false;

  /// {@macro catalog_release_sm}
  ///
  /// Creates a new instance of [CatalogReleaseSM].
  ///
  /// [_repository] - The repository for catalog operations
  CatalogReleaseSM({required this._repository})
    : super(const CatalogReleaseState.idle(), handler: restartable());

  /// Replace stale results when a link or a new selection changes the filter.
  Future<void> onRefresh(CatalogFilterEntity filter, {int firstPage = 1}) =>
      _load(filter, const CatalogReleaseState.idle(), firstPage);

  Future<void> onPagination(CatalogFilterEntity filter) async {
    if (_queued || !state.isIdle || state.pagination.isEndOfPage) return;
    await _load(filter, state, state.pagination.nextPage);
  }

  Future<void> _load(
    CatalogFilterEntity filter,
    CatalogReleaseState previous,
    int page,
  ) {
    _queued = true;
    return handle((emit) async {
      _queued = false;
      final releases = previous.release;
      final pagination = previous.pagination;
      emit(
        CatalogReleaseState.progress(
          release: releases,
          pagination: pagination.copyWith(currentPage: page),
        ),
      );

      try {
        final result = await _repository.readReleasesFromNetwork(
          query: filter.toQuery(page, _pageSize),
        );
        if (emit.isDone) return;
        emit(
          CatalogReleaseState.success(
            release: [...releases, ...result.data],
            pagination: result.meta.pagination,
          ),
        );
      } on Object catch (error, stackTrace) {
        if (emit.isDone) return;
        addError(error, stackTrace);
        if (releases.isEmpty) {
          emit(const CatalogReleaseState.fatalError());
          return;
        }
        emit(
          CatalogReleaseState.error(release: releases, pagination: pagination),
        );
      }
      emit(
        CatalogReleaseState.idle(
          release: state.release,
          pagination: state.pagination,
        ),
      );
    });
  }
}
