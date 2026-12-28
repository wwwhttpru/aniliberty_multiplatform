import 'package:aniliberty_multiplatform/src/common/site_page.dart';
import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/app/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/domain/torrent.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/domain/torrent_repository.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/widget/torrent_list.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_navigation/yx_navigation.dart';
import 'package:yx_scope/yx_scope.dart';
import 'package:yx_scope_flutter/yx_scope_flutter.dart';

import '../catalog/release_fixture.dart';

void main() {
  const routes = ReleaseRoute();
  for (final (route, limit) in [
    (routes.releaseLatestAll, 42),
    (routes.torrents, 20),
  ]) {
    testWidgets(
      '${route.id} prepends a failed page on retry without discarding page two',
      (tester) async {
        final scope = _ArchiveScope()..failPage = 1;
        await _open(tester, scope, route, page: 2);
        expect(scope.requests, [(2, limit)]);
        expect(find.text('Страница 2'), findsOneWidget);
        await tester.tap(find.text('Показать предыдущие'));
        await tester.pumpAndSettle();
        expect(find.text('Page 2'), findsOneWidget);
        await tester.tap(find.text('Повторить загрузку предыдущих'));
        await tester.pumpAndSettle();
        expect(scope.requests, [(2, limit), (1, limit), (1, limit)]);
        expect(find.text('Page 1'), findsOneWidget);
        expect(find.text('Page 2'), findsOneWidget);
        expect(find.text('Показать предыдущие'), findsNothing);
        final more = find.text('Показать ещё');
        await tester.ensureVisible(more);
        await tester.tap(more);
        await tester.pumpAndSettle();
        expect(scope.requests.lastOrNull, (3, limit));
        expect(find.text('Показать ещё'), findsNothing);
      },
    );

    testWidgets('${route.id} identifies an empty page beyond the archive', (
      tester,
    ) async {
      final scope = _ArchiveScope();
      await _open(tester, scope, route, page: 4);
      expect(scope.requests, [(4, limit)]);
      expect(find.textContaining('На этой странице нет'), findsOneWidget);
      expect(find.text('Показать предыдущие'), findsNothing);
      expect(find.text('Показать ещё'), findsNothing);
      await tester.tap(find.text('На первую страницу'));
      await tester.pumpAndSettle();
      expect(find.text('Page 1'), findsOneWidget);
    });

    testWidgets('${route.id} restores page one after a broken deep link', (
      tester,
    ) async {
      final scope = _ArchiveScope()..failPage = 99;
      await _open(tester, scope, route, page: 99);
      expect(scope.requests, [(99, limit)]);
      expect(find.text('Показать предыдущие'), findsNothing);
      await tester.tap(find.text('На первую страницу'));
      await tester.pumpAndSettle();
      // A linked archive must not replace the ordinary first-page cache.
      if (route == routes.releaseLatestAll) {
        expect(scope.requests, [(99, limit)]);
      } else {
        expect(scope.requests, [(99, limit), (1, limit)]);
      }
      expect(find.text('Page 1'), findsOneWidget);
      expect(find.text('На первую страницу'), findsNothing);
    });
  }
}

Future<void> _open(
  WidgetTester tester,
  _ArchiveScope scope,
  YxRoute route, {
  required int page,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 900);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final navigation = _Navigation(route, page);
  addTearDown(navigation.page.dispose);
  await tester.pumpWidget(
    ScopeProvider<AppContainerOutputScope>(
      holder: ScopeStateHolder(ScopeStateAvailable(scope: _App(navigation))),
      child: ScopeProvider<ReleasesContainerOutputScope>(
        holder: ScopeStateHolder(ScopeStateAvailable(scope: scope)),
        child: MaterialApp(
          home: AdaptiveScope(
            child: ValueListenableBuilder(
              valueListenable: navigation.page,
              builder: (context, current, child) =>
                  route == const ReleaseRoute().torrents
                  ? TorrentsScreen(initialPage: current)
                  : ReleasesLatestAllScreen(initialPage: current),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _Navigation extends Fake
    implements NavigationController, ModuleNavigationContainer {
  final YxRoute route;
  final ValueNotifier<int> page;
  _Navigation(this.route, int start) : page = ValueNotifier(start);

  @override
  NavigationController get navigationController => this;

  @override
  RouteNode mutate(RouteNode Function(MutableRouteNode) callback) {
    final root = const YxRoute(id: 'root').toNode(
      children: [
        route.toNode(arguments: {'page': page.value.toString()}),
      ],
    );
    final next = callback(root.toMutable());
    page.value = sitePage(next.children.single.arguments);
    return next;
  }
}

class _App extends Fake
    implements AppContainerOutputScope, NavigationContainerOutputScope {
  @override
  final ModuleNavigationContainer moduleNavigationContainer;
  _App(this.moduleNavigationContainer);

  @override
  NavigationContainerOutputScope get navigationScope => this;

  @override
  AppConfig get appConfig => const AppConfigImpl(urlConfig: AppUrlConfigImpl());
}

class _ArchiveScope extends Fake
    implements ReleasesContainerOutputScope, IReleaseRepository {
  final requests = <(int, int)>[];
  int? failPage;

  @override
  IReleaseRepository get releaseRepository => this;

  @override
  final ReleasesSM releasesLatestAllSM = _CachedFirstPage();

  @override
  late final IReleasesLatestAllWM releasesLatestAllWM = ReleasesLatestAllWM(
    releasesSM: releasesLatestAllSM,
  );

  @override
  late final ITorrentRepository torrentRepository = _Torrents(this);

  @override
  Future<AnimeCatalogReleaseModel> latest({
    required int page,
    required int limit,
  }) async {
    requests.add((page, limit));
    if (failPage == page) {
      failPage = null;
      throw const FormatException('Test failure');
    }
    return AnimeCatalogReleaseModel(
      data: [
        if (page <= 3)
          discoveryRelease(
            page,
            name: AnimeReleaseNameModel(main: 'Page $page'),
          ),
      ],
      meta: AnimeCommonMetaModel(
        pagination: AnimeCommonPaginationModel(
          total: 3,
          count: page <= 3 ? 1 : 0,
          perPage: limit,
          currentPage: page,
          totalPages: 3,
        ),
      ),
    );
  }
}

class _Torrents extends Fake implements ITorrentRepository {
  final _ArchiveScope scope;
  _Torrents(this.scope);

  @override
  Future<TorrentList> latest({required int page, required int limit}) async {
    final data = await scope.latest(page: page, limit: limit);
    return TorrentList(
      meta: data.meta,
      data: [
        for (final release in data.data)
          Torrent(
            id: page,
            size: 100,
            label: 'Season',
            seeders: 1,
            leechers: 1,
            release: release,
            updatedAt: DateTime.utc(2026),
            members: const [],
          ),
      ],
    );
  }
}

class _CachedFirstPage extends Fake implements ReleasesSM {
  @override
  ReleasesState get state => ReleasesState.success(
    releases: AnimeReleasesModel(
      releases: [
        discoveryRelease(1, name: const AnimeReleaseNameModel(main: 'Page 1')),
      ],
    ),
  );

  @override
  Stream<ReleasesState> get stream => const Stream.empty();
}
