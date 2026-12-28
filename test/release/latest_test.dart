import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/release/domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

import '../catalog/release_fixture.dart';

void main() {
  test('failed page can be retried without losing earlier releases', () async {
    final repository = _LatestRepository();
    final manager = ReleasesSM(repository: repository);
    addTearDown(manager.close);
    await manager.readLatest(2);
    await manager.readLatest(2);
    expect(manager.state.mapOrNull(success: (s) => s.failedToLoadMore), isTrue);
    expect(
      manager.state.mapOrNull(success: (s) => s.pagination?.currentPage),
      1,
    );

    await manager.readLatest(2);
    await manager.readLatest(2);
    expect(repository.pages, [1, 2, 2]);
    expect(
      manager.state.mapOrNull(
        success: (s) => s.releases.releases.map((r) => r.id),
      ),
      [1, 2, 3],
    );
  });

  test('concurrent requests load a single page', () async {
    final repository = _LatestRepository();
    final manager = ReleasesSM(repository: repository);
    addTearDown(manager.close);
    await Future.wait([manager.readLatest(2), manager.readLatest(2)]);
    expect(repository.pages, [1]);
  });
}

class _LatestRepository extends Fake implements IReleaseRepository {
  final pages = <int>[];

  @override
  Future<AnimeCatalogReleaseModel> latest({
    required int page,
    required int limit,
  }) async {
    pages.add(page);
    if (pages.length == 2) throw Exception('offline');
    return AnimeCatalogReleaseModel(
      data: [discoveryRelease(page), discoveryRelease(page + 1)],
      meta: AnimeCommonMetaModel(
        pagination: AnimeCommonPaginationModel(
          total: 4,
          count: 2,
          perPage: limit,
          currentPage: page,
          totalPages: 2,
        ),
      ),
    );
  }
}
