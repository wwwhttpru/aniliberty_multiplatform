import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/domain/domain.dart';
import 'package:collection/collection.dart';

/// Shares pending and completed requests while the franchise list is open.
class FranchiseReleaseCache {
  final IFranchisesRepository _repository;
  final _requests = <String, Future<List<AnimeReleaseModel>>>{};

  FranchiseReleaseCache(this._repository);

  /// Reuse existing requests even when scrolling defers new ones.
  Future<List<AnimeReleaseModel>>? lookup(String franchiseId) =>
      _requests[franchiseId];

  /// Returns releases in viewing order. A failed request can be retried.
  Future<List<AnimeReleaseModel>> read(String franchiseId) =>
      _requests.putIfAbsent(franchiseId, () => _load(franchiseId));

  Future<List<AnimeReleaseModel>> _load(String franchiseId) async {
    try {
      final franchise = await _repository.readFranchiseByIdFromNetwork(
        franchiseId: franchiseId,
      );
      final parts = franchise.franchiseReleases ?? const [];

      return parts
          .sortedBy((part) => part.sortOrder)
          .map((part) => part.release)
          .toList(growable: false);
    } on Object {
      final _ = _requests.remove(franchiseId);
      rethrow;
    }
  }
}
