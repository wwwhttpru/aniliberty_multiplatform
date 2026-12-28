import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/release/data/datasource/datasource.dart';
import 'package:aniliberty_multiplatform/src/features/release/domain/domain.dart';
import 'package:meta/meta.dart';

@immutable
final class ReleaseRepository implements IReleaseRepository {
  final IReleaseRemoteDB _remoteDB;

  const ReleaseRepository({
    required this._remoteDB,
  });

  @override
  Future<AnimeCatalogReleaseModel> latest({
    required int page,
    required int limit,
  }) => _remoteDB.latest(page: page, limit: limit);

  @override
  Future<AnimeReleasesModel> recommended(int releaseId) =>
      _remoteDB.recommended(releaseId);

  @override
  Future<AnimeReleasesModel> random({
    required int limit,
  }) => _remoteDB.releasesRandom(limit);

  @override
  Future<AnimeReleaseModel> releaseByAliasOrId(
    String aliasOrId,
  ) => _remoteDB.releasesByAliasOrID(aliasOrId);

  @override
  Future<AnimeReleaseEpisodeModel> episodeById(
    String releaseEpisodeId,
  ) => _remoteDB.releaseEpisodeById(releaseEpisodeId);
}
