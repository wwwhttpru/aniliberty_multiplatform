import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/genres/domain/domain.dart';
import 'package:meta/meta.dart';

/// {@template genre_releases_wm}
/// Widget model for the genre releases screen.
/// {@endtemplate}
abstract interface class IGenreReleasesWM {
  /// Loads the first page, requests more releases or retries a failed request.
  void loadNextPage();

  /// Automatically loads more releases only after a successful page.
  void onScrollList();
}

/// {@macro genre_releases_wm}
///
/// Manages the genre releases state and handles releases loading operations.
@immutable
class GenreReleasesWM implements IGenreReleasesWM {
  /// {@macro genre_releases_sm}
  final GenreReleasesSM _genreReleasesSM;

  /// {@macro genre_releases_wm}
  const GenreReleasesWM({
    required this._genreReleasesSM,
  });

  @override
  void loadNextPage() => unawaited(_genreReleasesSM.onPagination());

  @override
  void onScrollList() {
    if (_genreReleasesSM.state.isSuccess) loadNextPage();
  }
}
