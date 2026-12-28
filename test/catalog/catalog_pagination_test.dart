import 'dart:async';

import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

import 'release_fixture.dart';

class _Repository extends Fake implements ICatalogRepository {
  final requests = <AnimeCatalogQueryModel>[];
  final started = Completer<void>();
  final delayed = Completer<AnimeCatalogReleaseModel>();
  final failOnce = <int>{};
  int? delayPage;
  int totalPages = 6;
  bool overlap = false;

  List<int> get pages => requests.map((request) => request.page).toList();

  @override
  Future<AnimeCatalogReleaseModel> readReleasesFromNetwork({
    required AnimeCatalogQueryModel query,
  }) async {
    requests.add(query);
    final page = query.page;
    if (page == delayPage) {
      started.complete();
      return delayed.future;
    }
    if (failOnce.remove(page)) throw const FormatException('Test failure');
    return response(page);
  }

  AnimeCatalogReleaseModel response(int page) {
    final items = [
      if (page <= totalPages) ...[
        discoveryRelease(page),
        if (overlap) discoveryRelease(page + 1),
      ],
    ];
    return AnimeCatalogReleaseModel(
      data: items,
      meta: AnimeCommonMetaModel(
        pagination: AnimeCommonPaginationModel(
          currentPage: page,
          totalPages: totalPages,
          perPage: 30,
          total: totalPages * 30,
          count: items.length,
        ),
      ),
    );
  }
}

void main() {
  final filter = CatalogFilterEntity.initial().copyWith(search: 'Forest');
  late _Repository repository;
  late CatalogReleaseSM catalog;

  setUp(() {
    repository = _Repository();
    catalog = CatalogReleaseSM(repository: repository);
    addTearDown(catalog.close);
  });

  List<int> ids() => catalog.state.release.map((item) => item.id).toList();

  test(
    'deep-linked pages grow at both ends without moving the other cursor',
    () async {
      await catalog.onRefresh(filter, firstPage: 4);
      await catalog.onPagination(filter);
      await catalog.onPrevious(filter);
      expect(catalog.state.firstPage, 3);
      expect(catalog.state.pagination.currentPage, 5);
      await catalog.onPagination(filter);
      await catalog.onPagination(filter);
      await catalog.onPrevious(filter);
      await catalog.onPrevious(filter);
      await catalog.onPrevious(filter);
      expect(catalog.state.firstPage, 1);
      expect(catalog.state.hasPrevious, isFalse);
      expect(catalog.state.pagination.currentPage, 6);
      expect(repository.pages, [4, 5, 3, 6, 2, 1]);
      expect(ids(), [1, 2, 3, 4, 5, 6]);
      for (final query in repository.requests) {
        expect(query.limit, 30);
        expect(query.search, 'Forest');
      }
    },
  );

  test('failed first request retries its exact deep-linked page', () async {
    repository.failOnce.add(5);
    await catalog.onRefresh(filter, firstPage: 5);
    expect(catalog.state.isFatal, isTrue);
    expect(catalog.state.firstPage, 5);
    expect(catalog.state.hasPrevious, isFalse);
    await catalog.onPrevious(filter);
    await catalog.onPagination(filter);
    expect(repository.pages, [5, 5]);
    expect(ids(), [5]);
    expect(catalog.state.hasPrevious, isTrue);
  });

  test(
    'previous and next retries preserve both boundaries on failure',
    () async {
      await catalog.onRefresh(filter, firstPage: 3);
      repository.failOnce.addAll([2, 4]);
      await catalog.onPrevious(filter);
      expect(catalog.state.previousFailed, isTrue);
      expect(catalog.state.firstPage, 3);
      expect(catalog.state.pagination.currentPage, 3);
      expect(ids(), [3]);
      await catalog.onPrevious(filter);
      expect(catalog.state.previousFailed, isFalse);
      await catalog.onPagination(filter);
      expect(catalog.state.isError, isTrue);
      expect(catalog.state.previousFailed, isFalse);
      expect(catalog.state.firstPage, 2);
      expect(catalog.state.pagination.currentPage, 3);
      expect(ids(), [2, 3]);
      await catalog.onPagination(filter);
      expect(repository.pages, [3, 2, 2, 4, 4]);
      expect(ids(), [2, 3, 4]);
    },
  );

  for (final fail in [true, false]) {
    test(
      'a refresh supersedes a pending prepend (late failure $fail)',
      () async {
        await catalog.onRefresh(filter, firstPage: 3);
        repository.delayPage = 2;
        final before = catalog.onPrevious(filter);
        await repository.started.future;
        expect(catalog.state.isLoadingPrevious, isTrue);
        expect(catalog.state.firstPage, 3);
        expect(ids(), [3]);
        await catalog.onRefresh(filter.copyWith(search: 'new'));
        if (fail) {
          repository.delayed.completeError(const FormatException('obsolete'));
        } else {
          repository.delayed.complete(repository.response(2));
        }
        await before;
        expect(catalog.state.isSuccess, isTrue);
        expect(catalog.state.firstPage, 1);
        expect(catalog.state.pagination.currentPage, 1);
        expect(ids(), [1]);
        expect(repository.requests.lastOrNull?.search, 'new');
      },
    );
  }

  test(
    'pagination cannot displace a scheduled refresh or request duplicate pages',
    () async {
      final loading = catalog.onRefresh(filter, firstPage: 4);
      await catalog.onPagination(filter);
      await loading;
      final previous = catalog.onPrevious(filter);
      await catalog.onPrevious(filter);
      await previous;
      expect(repository.pages, [4, 3]);
      expect(ids(), [3, 4]);
    },
  );

  test('page overlap never introduces duplicate release IDs', () async {
    repository.overlap = true;
    await catalog.onRefresh(filter, firstPage: 3);
    await catalog.onPrevious(filter);
    await catalog.onPagination(filter);
    expect(ids(), [2, 3, 4, 5]);
  });

  test('an out-of-range link can recover the last available page', () async {
    await catalog.onRefresh(filter, firstPage: 300);
    expect(ids(), isEmpty);
    await catalog.onPrevious(filter);
    expect(repository.pages, [300, 6]);
    expect(catalog.state.firstPage, 6);
    expect(catalog.state.pagination.currentPage, 6);
    expect(ids(), [6]);
  });

  test('non-positive starting pages normalize to one', () async {
    await catalog.onRefresh(filter, firstPage: -1);
    await catalog.onPrevious(filter);
    expect(repository.pages, [1]);
    expect(catalog.state.hasPrevious, isFalse);
  });
}
