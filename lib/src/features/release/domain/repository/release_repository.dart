import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';

/// Репозиторий для получения информации о релизах (тайтлах)
abstract interface class IReleaseRepository {
  /// Retrieves a one-based page of recently updated releases.
  Future<AnimeCatalogReleaseModel> latest({
    required int page,
    required int limit,
  });

  /// Retrieves recommendations based on the given release.
  Future<AnimeReleasesModel> recommended(int releaseId);

  /// Возвращает данные по случайным релизам
  ///
  /// [limit] - Количество случайных релизов
  Future<AnimeReleasesModel> random({required int limit});

  /// Возвращает данные по релизу
  ///
  /// [aliasOrId] - Alias или Id релиза
  Future<AnimeReleaseModel> releaseByAliasOrId(String aliasOrId);

  /// Возвращает данные по эпизоду релиза
  ///
  /// [releaseEpisodeId] - Идентификатор эпизода
  Future<AnimeReleaseEpisodeModel> episodeById(
    String releaseEpisodeId,
  );
}
