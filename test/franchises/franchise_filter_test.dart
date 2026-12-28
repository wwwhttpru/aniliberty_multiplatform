import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/domain/entity/franchise_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final items = [
    _franchise(
      'Лес',
      'Forest',
      parts: 5,
      start: 2010,
      end: 2025,
      duration: 900,
    ),
    _franchise('Море', 'Sea', parts: 6, start: 2009, end: 2026, duration: 500),
    _franchise(
      'Берег',
      'Shore',
      parts: 2,
      start: 2020,
      end: 2027,
      duration: 100,
    ),
  ];

  test('search supports both title languages, spaces and mixed case', () {
    for (final query in [' shORE ', 'БЕРЕ']) {
      final result = FranchiseFilter(query: query).apply(items);
      expect(result.map((item) => item.name), ['Берег']);
    }
  });

  test('decade and part count combine with the ongoing filter', () {
    const filter = FranchiseFilter(
      period: FranchisePeriod.older,
      parts: FranchiseParts.many,
      ongoingSince: 2026,
    );
    expect(filter.apply(items).map((item) => item.name), ['Море']);
  });

  test('ongoing includes the current year and future releases', () {
    const filter = FranchiseFilter(ongoingSince: 2026);
    expect(filter.apply(items).map((item) => item.name), ['Море', 'Берег']);
  });

  test('sorts a copy with the requested ordering', () {
    for (final entry in {
      FranchiseSort.parts: ['Море', 'Лес', 'Берег'],
      FranchiseSort.name: ['Берег', 'Лес', 'Море'],
      FranchiseSort.newest: ['Берег', 'Море', 'Лес'],
      FranchiseSort.duration: ['Лес', 'Море', 'Берег'],
    }.entries) {
      final sorted = FranchiseFilter(sort: entry.key).apply(items);
      expect(sorted.map((item) => item.name), entry.value);
    }
    expect(items.map((item) => item.name), ['Лес', 'Море', 'Берег']);
  });
}

AnimeFranchiseModel _franchise(
  String name,
  String english, {
  required int parts,
  required int start,
  required int end,
  required int duration,
}) => AnimeFranchiseModel(
  id: name,
  name: name,
  nameEnglish: english,
  firstYear: start,
  lastYear: end,
  totalDurationInSeconds: duration,
  totalReleases: parts,
  totalEpisodes: parts,
  image: const PosterPreviewModel(optimized: PosterPreviewOptimizedModel()),
);
