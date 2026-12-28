import 'dart:async';

import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';

/// {@template i_search_repository}
/// Repository for search functionality.
/// {@endtemplate}
abstract interface class ISearchRepository {
  /// Searches for a list of titles by [query].
  ///
  /// [query] - Search query
  Future<AnimeSearchModel> searchReleases(
    String query, {
    required SearchCancellation cancellation,
  });
}

/// One signal per search, shared by the state manager, cache and transport.
final class SearchCancellation {
  final _cancelled = Completer<void>();

  bool get isCancelled => _cancelled.isCompleted;
  Future<void> get whenCancelled => _cancelled.future;

  void cancel() {
    if (!isCancelled) _cancelled.complete();
  }
}
