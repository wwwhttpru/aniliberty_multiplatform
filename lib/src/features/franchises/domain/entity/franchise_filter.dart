import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';

/// Sort order for the full franchise list.
enum FranchiseSort { parts, name, newest, duration }

/// Counts include films and specials.
enum FranchiseParts {
  two,
  few,
  many;

  bool matches(int count) => switch (this) {
    two => count == 2,
    few => count >= 3 && count <= 5,
    many => count >= 6,
  };
}

/// The decade is determined by the first part's year.
enum FranchisePeriod {
  recent,
  previous,
  older;

  bool matches(int year) => switch (this) {
    recent => year >= 2020,
    previous => year >= 2010 && year < 2020,
    older => year < 2010,
  };
}

/// Filters the already loaded list and sorts a separate snapshot.
class FranchiseFilter {
  final String query;
  final FranchiseSort sort;
  final FranchiseParts? parts;
  final FranchisePeriod? period;

  /// Include only franchises with a part scheduled this year or later.
  final int? ongoingSince;

  const FranchiseFilter({
    this.query = '',
    this.sort = FranchiseSort.parts,
    this.parts,
    this.period,
    this.ongoingSince,
  });

  List<AnimeFranchiseModel> apply(Iterable<AnimeFranchiseModel> source) {
    final text = query.trim().toLowerCase();
    return source.where((item) {
      if (parts?.matches(item.totalReleases) == false) return false;
      if (period?.matches(item.firstYear) == false) return false;
      final since = ongoingSince;
      if (since != null && item.lastYear < since) return false;
      return item.name.toLowerCase().contains(text) ||
          item.nameEnglish.toLowerCase().contains(text);
    }).toList()..sort(_compare);
  }

  int _compare(AnimeFranchiseModel a, AnimeFranchiseModel b) {
    final order = switch (sort) {
      FranchiseSort.parts => b.totalReleases.compareTo(a.totalReleases),
      FranchiseSort.name => 0,
      FranchiseSort.newest => b.lastYear.compareTo(a.lastYear),
      FranchiseSort.duration => b.totalDurationInSeconds.compareTo(
        a.totalDurationInSeconds,
      ),
    };
    if (order != 0) return order;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }
}
