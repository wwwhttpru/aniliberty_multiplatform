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

    /// Exclusive cutoff for the preset that groups all earlier releases.
    /// The catalog query still uses the inclusive [toYear].
    int? beforeYear,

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
  /// The catalog can include future releases, so the first preset starts
  /// at [currentYear] even when [maxYear] is later.
  /// For example, 1995–2027 in 2026 yields 2026, 2025, 2020–2024,
  /// 2010–2019, 2000–2009 and 1995–1999.
  static List<ReferencesYearsValue> _buildPresets({
    required int minYear,
    required int maxYear,
    required int currentYear,
  }) {
    if (minYear == maxYear) {
      return const [];
    }

    const firstDecadeYear = 2000;
    final presets = <ReferencesYearsValue>[];

    // Keep each preset within the catalog bounds and skip empty intersections.
    void addPreset(int from, int to, {int? beforeYear}) {
      final start = math.max(from, minYear);
      final end = math.min(to, maxYear);
      if (start > end) {
        return;
      }

      presets.add(
        ReferencesYearsValue(
          fromYear: start,
          toYear: end,
          // If the catalog ends earlier, show the actual range.
          beforeYear: end == to ? beforeYear : null,
        ),
      );
    }

    final previousYear = currentYear - 1;

    addPreset(currentYear, currentYear);
    addPreset(previousYear, previousYear);

    // The current and previous years have their own presets, so the
    // first decade may cover only part of its calendar years.
    var decadeEnd = previousYear - 1;
    while (decadeEnd >= firstDecadeYear) {
      final decadeStart = decadeEnd - (decadeEnd % 10);
      addPreset(decadeStart, decadeEnd);
      decadeEnd = decadeStart - 1;
    }

    addPreset(
      minYear,
      firstDecadeYear - 1,
      beforeYear: firstDecadeYear,
    );

    return presets;
  }
}
