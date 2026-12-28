import 'package:aniliberty_multiplatform/src/common/site_page.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/domain/entity/catalog_filter_entity.dart';
import 'package:meta/meta.dart';

/// Website query parameters are distinct from the API's f[...] parameters.
/// Resolve selections against the same options used by the filter sheet.
@immutable
final class CatalogLink {
  static const _choices = {
    'genres',
    'types',
    'seasons',
    'ageRatings',
    'publishStatuses',
    'productionStatuses',
    'sorting',
  };
  static final _codes = RegExp(r'^[a-zA-Z0-9_]+(,[a-zA-Z0-9_]+)*$');
  static final _years = RegExp(r'^[0-9]{4}-[0-9]{4}$');

  final Map<String, String> arguments;

  int get page => sitePage(arguments);
  bool get requiresReferences =>
      arguments.keys.any((key) => key != 'page' && key != 'search');

  CatalogLink._(Map<String, String> values)
    : arguments = Map.unmodifiable(values);

  factory CatalogLink.parse(Map<String, String> query) {
    final page = sitePage(query);
    final search = query['search']?.trim();
    final years = query['years'];
    return CatalogLink._({
      if (page > 1) 'page': '$page',
      if (search != null && search.isNotEmpty) 'search': search,
      if (years != null && _years.hasMatch(years)) 'years': years,
      for (final key in _choices)
        if (query[key] case final value?
            when value.length <= 2048 && _codes.hasMatch(value))
          key: value,
    });
  }

  factory CatalogLink.fromFilter(CatalogFilterEntity filter) =>
      CatalogLink.parse({
        if (filter.search case final search?) 'search': search,
        if (filter.year case final year?)
          'years': '${year.fromYear}-${year.toYear}',
        if (filter.genres.isNotEmpty) 'genres': filter.genres.keys.join(','),
        if (filter.types.isNotEmpty) 'types': filter.types.keys.join(','),
        if (filter.seasons.isNotEmpty) 'seasons': filter.seasons.keys.join(','),
        if (filter.ageRatings.isNotEmpty)
          'ageRatings': filter.ageRatings.keys.join(','),
        if (filter.publishStatuses.isNotEmpty)
          'publishStatuses': filter.publishStatuses.keys.join(','),
        if (filter.productionStatuses.isNotEmpty)
          'productionStatuses': filter.productionStatuses.keys.join(','),
        if (filter.sorting case final sorting?) 'sorting': sorting.value,
      });

  CatalogFilterEntity toFilter(AnimeCatalogReferencesModel? references) {
    final search = arguments['search'];
    if (references == null) {
      if (requiresReferences) throw StateError('Catalog references required');
      return CatalogFilterEntity.initial().copyWith(search: search);
    }
    return CatalogFilterEntity(
      search: search,
      genres: _select('genres', references.genres.genres, (item) => item.id),
      types: _select('types', references.types.types, (item) => item.value),
      seasons: _select(
        'seasons',
        references.seasons.seasons,
        (item) => item.value,
      ),
      ageRatings: _select(
        'ageRatings',
        references.ageRatings.ageRatings,
        (item) => item.value,
      ),
      publishStatuses: _select(
        'publishStatuses',
        references.publishStatuses.publishStatuses,
        (item) => item.value,
      ),
      productionStatuses: _select(
        'productionStatuses',
        references.productionStatuses.productionStatuses,
        (item) => item.value,
      ),
      sorting: references.sorting.sorting
          .where((item) => item.value == arguments['sorting'])
          .firstOrNull,
      year: _range(references.years),
    );
  }

  Map<K, T> _select<K extends Object, T>(
    String name,
    List<T> options,
    K Function(T) key,
  ) {
    final selected = arguments[name]?.split(',').toSet();
    if (selected == null) return {};
    return {
      for (final item in options)
        if (selected.contains(key(item).toString())) key(item): item,
    };
  }

  ReferencesYearsValue? _range(ReferencesYearsValue bounds) {
    final years = arguments['years'];
    if (years == null) return null;
    final from = int.parse(years.substring(0, 4));
    final to = int.parse(years.substring(5));
    if (from > to || from > bounds.toYear || to < bounds.fromYear) return null;
    return ReferencesYearsValue(
      fromYear: from < bounds.fromYear ? bounds.fromYear : from,
      toYear: to > bounds.toYear ? bounds.toYear : to,
    );
  }
}
