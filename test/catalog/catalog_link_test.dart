import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/domain/entity/catalog_link.dart';
import 'package:flutter_test/flutter_test.dart';

const _options = AnimeCatalogReferencesModel(
  genres: ReferencesGenresModel(
    genres: [
      ReferencesGenreModel(id: 8, name: 'Драма'),
      ReferencesGenreModel(id: 24, name: 'Вампиры'),
    ],
  ),
  types: ReferencesTypesModel(
    types: [ReferencesTypeModel(value: 'TV', description: 'TV')],
  ),
  ageRatings: ReferencesAgeRatingsModel(
    ageRatings: [
      ReferencesAgeRatingModel(
        value: 'R16_PLUS',
        label: '16+',
        description: '',
      ),
    ],
  ),
  seasons: ReferencesSeasonsModel(
    seasons: [ReferencesSeasonModel(value: 'winter', description: 'Зима')],
  ),
  sorting: ReferencesSortingModel(
    sorting: [
      ReferencesSortingValueModel(
        value: 'RATING_DESC',
        label: 'Рейтинг',
        description: '',
      ),
    ],
  ),
  publishStatuses: ReferencesPublishStatusesModel(
    publishStatuses: [
      ReferencesPublishStatusModel(value: 'IS_NOT_ONGOING', description: ''),
    ],
  ),
  productionStatuses: ReferencesProductionStatusesModel(
    productionStatuses: [
      ReferencesProductionStatusModel(
        value: 'IS_NOT_IN_PRODUCTION',
        description: '',
      ),
    ],
  ),
  years: ReferencesYearsValue(fromYear: 1990, toYear: 2026),
);

void main() {
  test('website selections round trip through the actual API filter', () {
    final link = CatalogLink.parse(
      Uri.parse(
        '/anime/catalog?types=TV&years=2020-2024&genres=24,8&seasons=winter'
        '&sorting=RATING_DESC&ageRatings=R16_PLUS&publishStatuses=IS_NOT_ONGOING'
        '&productionStatuses=IS_NOT_IN_PRODUCTION&search=Ночь&page=3',
      ).queryParameters,
    );
    expect(link.requiresReferences, isTrue);
    final filter = link.toFilter(_options);
    expect(filter.toQuery(link.page, 30).toQuery(), {
      'page': 3,
      'limit': 30,
      'f[genres]': '8,24',
      'f[types]': 'TV',
      'f[years][from_year]': 2020,
      'f[years][to_year]': 2024,
      'f[seasons]': 'winter',
      'f[sorting]': 'RATING_DESC',
      'f[age_ratings]': 'R16_PLUS',
      'f[publish_statuses]': 'IS_NOT_ONGOING',
      'f[production_statuses]': 'IS_NOT_IN_PRODUCTION',
      'f[search]': 'Ночь',
    });
    final updated = CatalogLink.fromFilter(filter);
    expect(updated.page, 1);
    expect(CatalogLink.parse(updated.arguments).toFilter(_options), filter);
  });

  test('empty text and malformed years are omitted before restoration', () {
    final filter = CatalogLink.parse(const {})
        .toFilter(null)
        .copyWith(
          search: '  ',
          year: const ReferencesYearsValue(fromYear: 999, toYear: 2020),
        );
    final updated = CatalogLink.fromFilter(filter);
    expect(updated.arguments, isEmpty);
    expect(updated.toFilter(_options).year, isNull);
  });

  test('discard unknown codes and clamp overlapping ranges', () {
    final link = CatalogLink.parse(const {
      'years': '1970-2000',
      'genres': '8,404,8',
      'types': 'XYZ',
      'sorting': 'invalid',
      'secret': 'xyz',
    });
    final filter = link.toFilter(_options);
    expect(filter.genres.keys, [8]);
    expect(filter.types, isEmpty);
    expect(filter.sorting, isNull);
    expect(
      filter.year,
      const ReferencesYearsValue(fromYear: 1990, toYear: 2000),
    );
    expect(link.arguments.containsKey('secret'), isFalse);
    for (final range in ['2030-2020', '2022-', '1888-1900']) {
      expect(
        CatalogLink.parse({'years': range}).toFilter(_options).year,
        isNull,
      );
    }
  });

  test('plain text needs no lookup and cannot override pagination', () {
    final link = CatalogLink.parse(const {
      'search': '  Ночь  ',
      'page': '-2',
      'genres': 'x&y',
      'limit': '1',
    });
    expect(link.requiresReferences, isFalse);
    expect(link.arguments, {'search': 'Ночь'});
    expect(link.toFilter(null).search, 'Ночь');
  });
}
