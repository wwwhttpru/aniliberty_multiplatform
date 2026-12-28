import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:meta/meta.dart';

abstract interface class IReleaseRemoteDB {
  /// Retrieves a one-based page of recently updated releases.
  Future<AnimeCatalogReleaseModel> latest({
    required int page,
    required int limit,
  });

  /// Retrieves recommendations scored against one specific release.
  Future<AnimeReleasesModel> recommended(int releaseId);

  /// Возвращает данные по случайным релизам
  ///
  /// [limit] - Количество случайных релизов
  Future<AnimeReleasesModel> releasesRandom(int limit);

  /// Возвращает данные по релизу
  ///
  /// [aliasOrId] - Alias или Id релиза
  Future<AnimeReleaseModel> releasesByAliasOrID(String aliasOrId);

  /// Возвращает данные по эпизоду релиза
  ///
  /// [releaseEpisodeId] - Идентификатор эпизода
  Future<AnimeReleaseEpisodeModel> releaseEpisodeById(
    String releaseEpisodeId,
  );
}

/// GET /anime/releases/latest and /recommended.
/// See <https://aniliberty.top/api/docs/v1>.
@immutable
final class ReleaseRemoteDB implements IReleaseRemoteDB {
  final AppNetwork _appNetwork;

  const ReleaseRemoteDB({required this._appNetwork});

  @override
  Future<AnimeCatalogReleaseModel> latest({
    required int page,
    required int limit,
  }) async {
    final response = await _appNetwork.coreV2.get<Map<String, Object?>>(
      '/anime/releases/latest',
      queryParameters: {'limit': limit, 'page': page},
    );
    final data = response.data;
    if (data == null) throw const FormatException('Missing latest releases');
    final result = AnimeCatalogReleaseModel.fromJson(data);
    if (result.meta.pagination.currentPage != page) {
      throw const FormatException('Unexpected latest releases page');
    }

    return result;
  }

  @override
  Future<AnimeReleasesModel> recommended(int releaseId) async {
    final response = await _appNetwork.coreV2.get<List<Object?>>(
      '/anime/releases/recommended',
      queryParameters: {'release_id': releaseId, 'limit': 12},
    );

    final data = response.data;
    if (data == null) throw const FormatException('Missing recommendations');
    return AnimeReleasesModel.fromJson({'releases': data});
  }

  @override
  Future<AnimeReleasesModel> releasesRandom(int limit) async {
    final response = await _appNetwork.coreV2.get<List<Object?>>(
      '/anime/releases/random',
      queryParameters: {'limit': limit},
    );

    final data = response.data;
    if (data == null) throw const FormatException('Missing release data');
    return AnimeReleasesModel.fromJson({'releases': data});
  }

  @override
  Future<AnimeReleaseModel> releasesByAliasOrID(String aliasOrId) async {
    final response = await _appNetwork.coreV2.get<Map<String, Object?>>(
      '/anime/releases/${Uri.encodeComponent(aliasOrId)}',
    );

    final data = response.data;
    if (data == null) throw const FormatException('Missing release data');
    return AnimeReleaseModel.fromJson(data);
  }

  @override
  Future<AnimeReleaseEpisodeModel> releaseEpisodeById(
    String releaseEpisodeId,
  ) async {
    final response = await _appNetwork.coreV2.get<Map<String, Object?>>(
      '/anime/releases/episodes/$releaseEpisodeId',
    );

    final data = response.data;
    if (data == null) throw const FormatException('Missing release data');
    return AnimeReleaseEpisodeModel.fromJson(data);
  }
}
