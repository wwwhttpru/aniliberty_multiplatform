import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/app/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/release/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/release/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/release/release_related_layout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_scope/yx_scope.dart';
import 'package:yx_scope_flutter/yx_scope_flutter.dart';

import '../catalog/release_fixture.dart';

void main() {
  testWidgets(
    'a failed recommendation can retry without reloading the franchise',
    (
      tester,
    ) async {
      final releases = _ReleasesScope();
      await tester.pumpWidget(
        MaterialApp(
          home: AdaptiveScope(
            child: ScopeProvider<AppContainerOutputScope>(
              holder: ScopeStateHolder(ScopeStateAvailable(scope: _AppScope())),
              child: ScopeProvider<ReleasesContainerOutputScope>(
                holder: ScopeStateHolder(ScopeStateAvailable(scope: releases)),
                child: const Scaffold(
                  body: CustomScrollView(
                    slivers: [ReleaseRelatedLayout(releaseId: 7)],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1. Part 1'), findsOneWidget);
      expect(find.text('2. Part 2'), findsOneWidget);
      await tester.tap(find.text('Загрузить рекомендации'));
      await tester.pumpAndSettle();
      expect(find.text('Похожих релизов пока нет'), findsOneWidget);
      expect(releases.franchisesRepository.calls, [7]);
      expect(releases.releaseRepository.calls, [7, 7]);

      await tester.tap(find.text('2. Part 2'));
      expect(releases.navigationInteractor.opened, ['release-8']);
    },
  );
}

class _AppScope extends Fake implements AppContainerOutputScope {
  @override
  AppConfig get appConfig => const AppConfigImpl(urlConfig: AppUrlConfigImpl());
}

class _ReleasesScope extends Fake implements ReleasesContainerOutputScope {
  @override
  final _Franchises franchisesRepository = _Franchises();
  @override
  final _Recommendations releaseRepository = _Recommendations();
  @override
  final _Navigation navigationInteractor = _Navigation();
}

class _Navigation extends Fake implements IReleasesNavigationInteractor {
  final opened = <String>[];
  @override
  void openRelease(String aliasOrId) => opened.add(aliasOrId);
}

class _Franchises extends Fake implements IFranchisesRepository {
  final calls = <int>[];

  @override
  Future<AnimeFranchisesModel> readFranchisesByReleaseIdFromNetwork({
    required int releaseId,
  }) async {
    calls.add(releaseId);
    return AnimeFranchisesModel(
      franchises: [
        AnimeFranchiseModel(
          id: 'franchise',
          name: 'Saga',
          nameEnglish: 'Saga',
          lastYear: 2026,
          firstYear: 2025,
          totalReleases: 2,
          totalEpisodes: 2,
          totalDurationInSeconds: 2400,
          image: const PosterPreviewModel(
            optimized: PosterPreviewOptimizedModel(),
          ),
          franchiseReleases: [
            for (final order in [2, 1])
              AnimeFranchiseReleaseModel(
                id: 'part-$order',
                sortOrder: order,
                releaseId: order + 6,
                franchiseId: 'franchise',
                release: discoveryRelease(
                  order + 6,
                  name: AnimeReleaseNameModel(main: 'Part $order'),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Recommendations extends Fake implements IReleaseRepository {
  final calls = <int>[];
  @override
  Future<AnimeReleasesModel> recommended(int releaseId) async {
    calls.add(releaseId);
    if (calls.length == 1) throw Exception('offline');
    return const AnimeReleasesModel(releases: []);
  }
}
