import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:aniliberty_multiplatform/src/features/search/domain/domain.dart';

/// {@template i_anime_search_wm}
/// Interface for anime search widget model.
/// {@endtemplate}
abstract interface class IAnimeSearchWM {
  /// Opens the search.
  void open();

  /// Closes the search.
  void close();

  /// Stop an unfinished search when the screen leaves the navigator.
  void cancelPending();

  /// Processes the input text.
  void search(String value);

  /// Runs the current query again without waiting for input.
  void retry();

  /// Opens the release.
  ///
  /// [aliasOrId] - The alias or ID of the release.
  void openRelease(String aliasOrId);

  /// Search query.
  String get query;
}

/// {@macro i_anime_search_wm}
///
/// Implementation of [IAnimeSearchWM].
///
/// Manages the search functionality and navigation.
final class AnimeSearchWM implements IAnimeSearchWM {
  /// {@macro anime_search_sm}
  final AnimeSearchSM _animeSearchSM;

  /// {@macro i_search_navigation_interactor}
  final ISearchNavigationInteractor _searchNavigationInteractor;

  /// {@macro i_search_navigation_interactor}
  final IReleasesNavigationInteractor _releasesNavigationInteractor;

  static const _inputDelay = Duration(milliseconds: 300);
  Timer? _debounce;

  /// Current search query.
  @override
  String query;

  /// {@macro anime_search_wm}
  ///
  /// Creates a new instance of [AnimeSearchWM].
  ///
  /// [_animeSearchSM] - The state manager for the anime search.
  /// [_searchNavigationInteractor] - The interactor for the search navigation.
  /// [_releasesNavigationInteractor] - The interactor for the releases navigation.
  AnimeSearchWM({
    required this._animeSearchSM,
    required this._searchNavigationInteractor,
    required this._releasesNavigationInteractor,
  }) : query = '';

  @override
  void open() => _searchNavigationInteractor.openSearch();

  @override
  void close() {
    cancelPending();
    _searchNavigationInteractor.closeSearch();
  }

  @override
  void cancelPending() {
    if ((_debounce?.isActive ?? false) || _animeSearchSM.hasPendingRequest) {
      search('');
    }
  }

  Future<void> dispose() async {
    cancelPending();
  }

  @override
  void openRelease(String aliasOrId) {
    assert(aliasOrId.isNotEmpty, 'AliasOrId must not be empty');
    _releasesNavigationInteractor.openRelease(aliasOrId);
    close();
  }

  @override
  void search(String value) {
    final newQuery = value.trim();
    if (newQuery == query) return;
    query = newQuery;
    _debounce?.cancel();
    unawaited(_animeSearchSM.queryChanged(query));
    if (query.isNotEmpty) _debounce = Timer(_inputDelay, _runSearch);
  }

  @override
  void retry() {
    _debounce?.cancel();
    _runSearch();
  }

  void _runSearch() => unawaited(_animeSearchSM.search(query));
}
