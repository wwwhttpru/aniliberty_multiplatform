import 'package:aniliberty_multiplatform/src/datasource_v2/anime_catalog/references_age_ratings_model.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/anime_catalog/references_genres_model.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/anime_catalog/references_production_statuses_model.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/anime_catalog/references_publish_statuses_model.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/anime_catalog/references_seasons_model.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/anime_catalog/references_sorting_model.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/anime_catalog/references_types_model.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/anime_catalog/references_years_model.dart';
import 'package:collection/collection.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'anime_catalog_references_model.freezed.dart';

@freezed
abstract class AnimeCatalogReferencesModel with _$AnimeCatalogReferencesModel {
  const factory AnimeCatalogReferencesModel({
    required ReferencesAgeRatingsModel ageRatings,
    required ReferencesGenresModel genres,
    required ReferencesProductionStatusesModel productionStatuses,
    required ReferencesPublishStatusesModel publishStatuses,
    required ReferencesSeasonsModel seasons,
    required ReferencesSortingModel sorting,
    required ReferencesTypesModel types,
    required ReferencesYearsValue years,

    /// Quick selections derived from the available years when references load.
    required List<ReferencesYearsValue> yearPresets,
  }) = _AnimeCatalogReferencesModel;
}

@freezed
abstract class ReferencesYearsValue with _$ReferencesYearsValue {
  const factory ReferencesYearsValue({
    /// Минимальный год
    required int fromYear,

    /// Максимальный год
    required int toYear,
  }) = _ReferencesYearsValue;

  factory ReferencesYearsValue.fromYears(ReferencesYearsModel value) {
    // The API can return the years in either order, or only one year.
    return ReferencesYearsValue(
      fromYear: value.years.minOrNull ?? 1990,
      toYear: value.years.maxOrNull ?? DateTime.timestamp().year,
    );
  }
}
