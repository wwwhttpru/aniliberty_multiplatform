import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/genres/genres.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../catalog/discovery_host.dart';
import '../catalog/release_fixture.dart';

void main() {
  testWidgets(
    'a short list can load and retry the next page without scrolling',
    (tester) async {
      final repository = _GenresRepository();
      final manager = GenreReleasesSM(genreId: 7, repository: repository);
      await tester.pumpWidget(
        discoveryHost<GenreReleasesContainerOutputScope>(
          _Scope(manager),
          const GenreReleasesScreen(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Показать ещё'));
      await tester.pumpAndSettle();
      expect(manager.state.release, hasLength(1));
      await tester.tap(find.text('Повторить загрузку'));
      await tester.pumpAndSettle();
      expect(repository.pages, [1, 2, 2]);
      expect(find.text('Показать ещё'), findsNothing);
      expect(find.text('Повторить загрузку'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await manager.close();
    },
  );

  test('a missing response body allows retrying the first page', () async {
    final repository = _GenresRepository(missingBody: true);
    final manager = GenreReleasesSM(genreId: 7, repository: repository);
    addTearDown(manager.close);
    await manager.onPagination();
    expect(manager.state.isError, isTrue);
    await manager.onPagination();
    expect(manager.state.isSuccess, isTrue);
    expect(repository.pages, [1, 1]);
  });

  test(
    'retry after an error uses the failed page without losing releases',
    () async {
      final repository = _GenresRepository();
      final manager = GenreReleasesSM(genreId: 7, repository: repository);
      addTearDown(manager.close);

      await manager.onPagination();
      await manager.onPagination();
      expect(manager.state.isError, isTrue);
      expect(manager.state.pagination.currentPage, 1);
      expect(manager.state.release, hasLength(1));

      await manager.onPagination();
      await manager.onPagination();
      expect(manager.state.isSuccess, isTrue);
      expect(manager.state.release, hasLength(2));
      expect(repository.pages, [1, 2, 2]);
    },
  );

  test(
    'a linked page prepends with retry, then appends after the original page',
    () async {
      final repository = _GenresRepository(totalPages: 3);
      final manager = GenreReleasesSM(
        genreId: 9,
        repository: repository,
        firstPage: 2,
      );
      addTearDown(manager.close);
      await manager.onPagination();
      expect(manager.state.release.map((item) => item.id), [2]);
      await manager.onPagination(previous: true);
      expect(manager.state.previousFailed, isTrue);
      expect(manager.state.firstPage, 2);
      await manager.onPagination(previous: true);
      expect(manager.state.firstPage, 1);
      expect(manager.state.pagination.currentPage, 2);
      await manager.onPagination(previous: true);
      await manager.onPagination();
      expect(manager.state.release.map((item) => item.id), [1, 2, 3]);
      expect(repository.pages, [2, 1, 1, 3]);
      expect(repository.limits, everyElement(18));
    },
  );

  test('duplicate scroll events cannot skip a page', () async {
    final repository = _GenresRepository();
    final manager = GenreReleasesSM(genreId: 7, repository: repository);
    addTearDown(manager.close);

    await Future.wait([manager.onPagination(), manager.onPagination()]);
    expect(repository.pages, [1]);
  });
}

class _Scope extends Fake implements GenreReleasesContainerOutputScope {
  @override
  final GenreReleasesSM genreReleasesSM;
  @override
  final GenreReleasesWM genreReleasesWM;
  _Scope(this.genreReleasesSM)
    : genreReleasesWM = GenreReleasesWM(genreReleasesSM: genreReleasesSM);
}

class _GenresRepository extends Fake implements IGenresRepository {
  final pages = <int>[];
  final limits = <int>[];
  final int totalPages;

  final bool missingBody;

  _GenresRepository({this.totalPages = 2, this.missingBody = false});

  @override
  Future<AnimeGenreReleasesModel> readReleasesByGenreIdFromNetwork({
    required int genreId,
    required int page,
    required int limit,
  }) async {
    pages.add(page);
    limits.add(limit);
    if (missingBody && pages.length == 1) {
      throw ArgumentError.notNull('response');
    }
    if (!missingBody && pages.length == 2) throw Exception('offline');
    return AnimeGenreReleasesModel(
      data: [discoveryRelease(page)],
      meta: AnimeCommonMetaModel(
        pagination: AnimeCommonPaginationModel(
          currentPage: page,
          totalPages: totalPages,
          perPage: 1,
          total: 2,
          count: 1,
        ),
      ),
    );
  }
}
