import 'dart:async';

import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/data/datasource/catalog_remote_db.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/domain/repository/catalog_repository.dart';
import 'package:meta/meta.dart';

/// {@macro i_catalog_repository}
///
/// Implementation of [ICatalogRepository] that aggregates data from
/// [ICatalogRemoteDB] to provide catalog functionality.
@immutable
class CatalogRepository implements ICatalogRepository {
  /// {@macro i_catalog_remote_db}
  final ICatalogRemoteDB _remoteDB;

  /// {@macro i_catalog_repository}
  ///
  /// Creates a new instance of [CatalogRepository].
  ///
  /// [_remoteDB] - The remote data source for catalog data
  const CatalogRepository({
    required this._remoteDB,
  });

  @override
  Future<AnimeCatalogReleaseModel> readReleasesFromNetwork({
    required AnimeCatalogQueryModel query,
  }) => _remoteDB.releases(query: query);

  @override
  Future<AnimeCatalogReferencesModel> readReferencesFromNetwork() async {
    final (
      ageRatings,
      genres,
      productionStatuses,
      publishStatuses,
      seasons,
      sorting,
      types,
      years,
    ) = await (
      _remoteDB.referencesAgeRatings(),
      _remoteDB.referencesGenres(),
      _remoteDB.referencesProductionStatuses(),
      _remoteDB.referencesPublishStatuses(),
      _remoteDB.referencesSeasons(),
      _remoteDB.referencesSorting(),
      _remoteDB.referencesTypes(),
      _remoteDB.referencesYears(),
    ).wait;

    return AnimeCatalogReferencesModel(
      ageRatings: ageRatings,
      genres: genres,
      productionStatuses: productionStatuses,
      publishStatuses: publishStatuses,
      seasons: seasons,
      sorting: sorting,
      types: types,
      years: ReferencesYearsValue.fromYears(years),
    );
  }
}
