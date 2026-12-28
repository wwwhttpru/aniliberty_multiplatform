import 'package:meta/meta.dart';
import 'package:yx_navigation/yx_navigation.dart';

/// {@template release_route}
/// Route configuration for release screens.
///
/// Provides route definitions and utilities for navigating to release screens.
/// {@endtemplate}
@immutable
class ReleaseRoute {
  /// Release screen ID.
  YxRoute get release => const YxRoute(id: 'release');

  /// Release latest all screen ID.
  YxRoute get releaseLatestAll => const YxRoute(id: 'releases-latest-all');

  /// Global torrent archive, accessible from any tab.
  YxRoute get torrents => const YxRoute(id: 'torrents');

  /// Release screen argument key.
  String get releaseAliasOrId => 'alias_or_id';

  /// Reuse the release holder while viewing its comments.
  String get section => 'section';
  String get comments => 'comments';

  /// Get alias or id from map.
  String? getAliasOrIDFromMap(Map<String, String> map) {
    final value = map[releaseAliasOrId]?.trim();
    if (value == null || value.isEmpty || value == '.' || value == '..') {
      return null;
    }
    return value;
  }

  /// {@macro release_route}
  const ReleaseRoute();
}
