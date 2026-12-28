import 'dart:async';

import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/widget/widget_model/catalog_release_wm.dart';
import 'package:aniliberty_multiplatform/src/features/release/domain/interactor/releases_navigation_interactor.dart';
import 'package:flutter_test/flutter_test.dart';

import '../catalog/release_fixture.dart';

void main() {
  test('search uses the applied filter after a sheet was dismissed', () async {
    final filters = CatalogFilterSM();
    addTearDown(filters.close);
    filters.yearUpdate(2020, 2023);
    await filters.submit();
    filters.yearUpdate(2024, 2026);
    await filters.searchUpdate('  Naruto  ');
    expect(filters.state.filter.search, 'Naruto');
    expect(filters.state.filter.year?.fromYear, 2020);
    expect(filters.state.filter.year?.toYear, 2023);
  });

  test('reopening a dismissed sheet discards unsaved edits', () async {
    final filters = CatalogFilterSM();
    addTearDown(filters.close);
    filters.yearUpdate(2024, 2026);
    await filters.beginEdit();
    expect(filters.state.filter, CatalogFilterEntity.initial());
  });

  test('reset clears the search and the applied filter', () async {
    final filters = CatalogFilterSM();
    addTearDown(filters.close);
    await filters.searchUpdate('Naruto');
    filters.yearUpdate(2024, 2026);
    await filters.submit();
    await filters.reset();
    await filters.beginEdit();
    expect(filters.state.filter, CatalogFilterEntity.initial());
  });

  testWidgets('clearing before debounce cancels the typed query', (
    tester,
  ) async {
    final repository = _CatalogRepository();
    final releases = CatalogReleaseSM(repository: repository);
    final filters = CatalogFilterSM();
    final wm = CatalogReleaseWM(
      catalogNavigationInteractor: _Navigation(),
      releasesNavigationInteractor: _ReleaseNavigation(),
      catalogReleaseSM: releases,
      catalogFilterSM: filters,
    );
    await wm.init();
    addTearDown(() async {
      await wm.dispose();
      await filters.close();
      await releases.close();
    });
    wm.onSearch('Naruto');
    await tester.pump(const Duration(milliseconds: 150));
    wm.onSearch('');
    await tester.pump(const Duration(milliseconds: 300));
    expect(repository.pages, isEmpty);
    expect(wm.search, isEmpty);
  });

  testWidgets('only the final link applies without rewriting its page', (
    tester,
  ) async {
    final navigation = _Navigation();
    final filters = CatalogFilterSM();
    final repository = _CatalogRepository();
    final releases = CatalogReleaseSM(repository: repository);
    final wm = CatalogReleaseWM(
      catalogNavigationInteractor: navigation,
      releasesNavigationInteractor: _ReleaseNavigation(),
      catalogFilterSM: filters,
      catalogReleaseSM: releases,
    );
    await wm.init();
    addTearDown(() async {
      await wm.dispose();
      await filters.close();
      await releases.close();
    });
    final empty = CatalogFilterEntity.initial();
    final latest = empty.copyWith(search: 'last');
    wm
      ..onSearch('stale')
      ..cancelPendingSearch();
    await tester.pump(const Duration(milliseconds: 350));
    expect(repository.pages, isEmpty);
    wm
      ..openPage(empty.copyWith(search: 'first'), 2)
      ..openPage(latest, 3);
    await tester.pumpAndSettle();
    expect(repository.pages.lastOrNull, 3);
    expect(filters.state.filter, latest);
    expect(navigation.changes, isEmpty);
    wm.onFirst();
    await tester.pumpAndSettle();
    expect(repository.pages.lastOrNull, 1);
    expect(navigation.changes.singleOrNull, {'search': 'last'});
    wm.onSearch('next');
    await tester.pump(const Duration(milliseconds: 350));
    expect(navigation.changes.lastOrNull, {'search': 'next'});
    final count = repository.pages.length;
    wm.openPage(filters.state.filter, 1);
    await tester.pumpAndSettle();
    expect(repository.pages.length, count);
  });

  test('retry loads the same page and stops at the last page', () async {
    final repository = _CatalogRepository();
    final manager = CatalogReleaseSM(repository: repository);
    addTearDown(manager.close);
    final filter = CatalogFilterEntity.initial();
    await manager.onPagination(filter);
    await manager.onPagination(filter);
    expect(manager.state.isError, isTrue);
    expect(manager.state.release, hasLength(1));
    expect(manager.state.pagination.currentPage, 1);
    await manager.onPagination(filter);
    await manager.onPagination(filter);
    expect(manager.state.release, hasLength(2));
    expect(repository.pages, [1, 2, 2]);
  });

  test('refresh discards a pending page for a different filter', () async {
    final repository = _CatalogRepository();
    final manager = CatalogReleaseSM(repository: repository);
    addTearDown(manager.close);
    final filter = CatalogFilterEntity.initial();
    final old = manager.onRefresh(filter.copyWith(search: 'old'));
    await repository.started.future;
    await manager.onRefresh(filter.copyWith(search: 'new'));
    repository.pending.complete(
      AnimeCatalogReleaseModel(data: const [], meta: _meta(2)),
    );
    await old;
    expect(manager.state.pagination.currentPage, 1);
    expect(manager.state.release, hasLength(1));
  });
}

class _Navigation extends Fake implements ICatalogNavigationInteractor {
  final changes = <Map<String, String>>[];
  @override
  void updateArguments(Map<String, String> arguments) => changes.add(arguments);
}

class _ReleaseNavigation extends Fake
    implements IReleasesNavigationInteractor {}

class _CatalogRepository extends Fake implements ICatalogRepository {
  final pages = <int>[];
  final started = Completer<void>();
  final pending = Completer<AnimeCatalogReleaseModel>();

  @override
  Future<AnimeCatalogReleaseModel> readReleasesFromNetwork({
    required AnimeCatalogQueryModel query,
  }) async {
    pages.add(query.page);
    if (query.search == 'old') {
      started.complete();
      return pending.future;
    }
    if (query.page == 2 && pages.length == 2) throw Exception('offline');
    return AnimeCatalogReleaseModel(
      data: [discoveryRelease(query.page)],
      meta: _meta(query.page),
    );
  }
}

AnimeCommonMetaModel _meta(int page) => AnimeCommonMetaModel(
  pagination: AnimeCommonPaginationModel(
    currentPage: page,
    totalPages: 2,
    perPage: 1,
    total: 2,
    count: 1,
  ),
);
