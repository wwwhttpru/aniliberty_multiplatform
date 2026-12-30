import 'package:aniliberty_multiplatform/src/features/search/domain/repository/search_repository.dart';
import 'package:aniliberty_multiplatform/src/features/search/domain/state/anime_search_state.dart';
import 'package:yx_state/yx_state.dart';
import 'package:yx_state_transformers/yx_state_transformers.dart';

/// {@template anime_search_sm}
/// State manager for anime search feature.
///
/// Manages the search state and handles search operations.
/// {@endtemplate}
class AnimeSearchSM extends StateManager<AnimeSearchState> {
  /// {@macro i_search_repository}
  final ISearchRepository _repository;

  SearchCancellation? _active;

  bool get hasPendingRequest => _active != null;

  /// {@macro anime_search_sm}
  ///
  /// Creates a new instance of [AnimeSearchSM].
  ///
  /// [_repository] - The repository for search operations
  AnimeSearchSM({
    required this._repository,
  }) : super(const AnimeSearchState.idle(), handler: restartable());

  /// Invalidate the previous request as soon as the text changes.
  Future<void> queryChanged(String query) {
    _cancelActive();
    return handle((emit) async {
      emit(
        query.isEmpty
            ? const AnimeSearchState.idle()
            : const AnimeSearchState.progress(),
      );
    }, identifier: 'queryChanged');
  }

  Future<void> search(String query) {
    if (query.isEmpty) return queryChanged(query);
    _cancelActive();
    final cancellation = SearchCancellation();
    _active = cancellation;
    return handle((emit) async {
      if (cancellation.isCancelled) return;
      emit(const AnimeSearchState.progress());
      try {
        final result = await _repository.searchReleases(
          query,
          cancellation: cancellation,
        );
        if (emit.isDone || cancellation.isCancelled) return;
        emit(AnimeSearchState.success(animeSearch: result));
      } on Object catch (error, stackTrace) {
        if (emit.isDone || cancellation.isCancelled) return;
        // The API decoder can reject a missing body or an invalid field type.
        if (error is! Exception &&
            error is! ArgumentError &&
            error is! TypeError) {
          rethrow;
        }
        emit(const AnimeSearchState.error());
        addError(error, stackTrace);
      } finally {
        if (identical(_active, cancellation)) _active = null;
      }
    }, identifier: 'search');
  }

  void _cancelActive() {
    _active?.cancel();
    _active = null;
  }

  @override
  Future<void> close() {
    _cancelActive();
    return super.close();
  }
}
