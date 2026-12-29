import 'dart:math' as math;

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
  }) = _AnimeCatalogReferencesModel;
}

@freezed
abstract class ReferencesYearsValue with _$ReferencesYearsValue {
  const factory ReferencesYearsValue({
    /// Минимальный год
    required int fromYear,

    /// Максимальный год
    required int toYear,

    /// Only [ReferencesYearsValue.fromYears] builds presets. A selected
    /// range or an individual preset has no nested presets.
    @Default(<ReferencesYearsValue>[]) List<ReferencesYearsValue> presets,
  }) = _ReferencesYearsValue;

  factory ReferencesYearsValue.fromYears(ReferencesYearsModel value) {
    // The API can return the years in either order, or only one year.
    final currentYear = DateTime.timestamp().year;
    final fromYear = value.years.minOrNull ?? 1990;
    final toYear = value.years.maxOrNull ?? currentYear;

    return ReferencesYearsValue(
      fromYear: fromYear,
      toYear: toYear,
      presets: _buildPresets(
        minYear: fromYear,
        maxYear: toYear,
        currentYear: currentYear,
      ),
    );
  }

  /// Groups release years into inclusive ranges, newest first.
  ///
  /// The API lists individual years, including upcoming releases. Anchor the
  /// shortcuts to [currentYear] so a future release cannot shift the presets.
  /// In 2026 this gives 2026, 2025, 2020–2024, 2010–2019, 2000–2009 and
  /// a single range for everything before 2000.
  static List<ReferencesYearsValue> _buildPresets({
    required int minYear,
    required int maxYear,
    required int currentYear,
  }) {
    if (minYear == maxYear) {
      return const [];
    }

    final periods = <ReferencesYearsValue>[];

    // Keep each preset within the catalog bounds and skip empty intersections.
    void addPeriod(int from, int to) {
      final start = math.max(from, minYear);
      final end = math.min(to, maxYear);
      if (start > end) {
        return;
      }

      periods.add(ReferencesYearsValue(fromYear: start, toYear: end));
    }

    final previousYear = currentYear - 1;
    addPeriod(currentYear, currentYear);
    addPeriod(previousYear, previousYear);

    // The two newest years already have their own presets, so the first
    // decade may be partial. Each next range ends just before the last one.
    var decadeEnd = previousYear - 1;
    while (decadeEnd >= 2000) {
      final decadeStart = decadeEnd - (decadeEnd % 10);
      addPeriod(decadeStart, decadeEnd);
      decadeEnd = decadeStart - 1;
    }

    addPeriod(minYear, 1999);
    return periods;
  }
}
