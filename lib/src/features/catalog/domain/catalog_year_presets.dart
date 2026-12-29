import 'dart:math' as math;

import 'package:aniliberty_multiplatform/src/datasource_v2/anime_catalog/anime_catalog_references_model.dart';

/// Groups release years into inclusive ranges, newest first.
///
/// The API lists individual years, including upcoming releases. Anchor the
/// shortcuts to [currentYear] so a future release cannot shift the presets.
/// In 2026 this gives 2026, 2025, 2020–2024, 2010–2019, 2000–2009 and
/// a single range for everything before 2000.
List<ReferencesYearsValue> buildCatalogYearPresets({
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
