import 'package:aniliberty_multiplatform/src/core/navigation/base/navigation_container.dart';
import 'package:aniliberty_multiplatform/src/core/navigation/host/host_route_node_guard.dart';
import 'package:aniliberty_multiplatform/src/features/app/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/app/router/router.dart';
import 'package:aniliberty_multiplatform/src/features/app/router/site_link.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/domain/interactor/catalog_navigation_interactor.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/router/catalog_navigation_module.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/router/catalog_route.dart';
import 'package:aniliberty_multiplatform/src/features/feed/router/feed_navigation_module.dart';
import 'package:aniliberty_multiplatform/src/features/feed/router/feed_route.dart';
import 'package:aniliberty_multiplatform/src/features/more/router/more_navigation_module.dart';
import 'package:aniliberty_multiplatform/src/features/more/router/more_route.dart';
import 'package:aniliberty_multiplatform/src/features/tab_bar/router/router.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yx_navigation/yx_navigation.dart';
import 'package:yx_scope/yx_scope.dart';
import 'package:yx_scope_flutter/yx_scope_flutter.dart';

void main() {
  testWidgets('a direct link survives tab guards, Back and host disposal', (
    tester,
  ) async {
    const app = AppRoute();
    final sync = GuardSync();
    addTearDown(sync.close);
    final guards = HostRouteNodeGuardConfiguration(
      redirectGuard: const RedirectRouteNodeGuard(),
    );
    final manager = RouteNodeStateManager(
      routeNode: app.root.toNode(),
      routeNodeGuard: guards,
      guardSync: sync,
    );
    addTearDown(manager.close);
    final host = HostNavigationContainer(
      hostModule: const AppNavigationModule(),
      stateManager: manager,
      guardSync: sync,
      routeNodeGuard: guards,
      modules: [
        TabBarNavigationModule(
          route: TabBarRoute(
            parentRoute: app.root,
            tab: app.tabBar,
            feedTab: app.feedTab,
            catalogTab: app.catalogTab,
            moreTab: app.moreTab,
          ),
        ),
        FeedNavigationModule(route: FeedRoute(feedTab: app.feedTab)),
        CatalogNavigationModule(
          route: CatalogRoute(catalogTab: app.catalogTab),
        ),
        MoreNavigationModule(route: MoreRoute(moreTab: app.moreTab)),
      ],
    )..initialize();
    addTearDown(host.dispose);
    final router = host.routerConfig;
    final parser = router.routeInformationParser;
    if (parser == null) fail('Missing route information parser');
    final initial = await parser.parseRouteInformation(
      RouteInformation(uri: Uri.parse('/anime/releases/one-piece')),
    );
    await router.routerDelegate.setInitialRoutePath(initial);
    await tester.pump();
    expect(manager.state.children.lastOrNull?.route.id, 'release');
    expect(manager.state.findByRoute(app.tabBar)?.children.length, 3);

    manager.pop();
    await tester.pump();
    expect(manager.state.children.singleOrNull?.route, app.tabBar);
    final catalog = await parser.parseRouteInformation(
      RouteInformation(uri: Uri.parse('/anime/catalog')),
    );
    await router.routerDelegate.setNewRoutePath(catalog);
    final filters =
        CatalogNavigationInteractor(
            navigationController: host.navigationController,
            route: CatalogRoute(catalogTab: app.catalogTab),
          )
          ..openFilter()
          ..openFilter();
    expect(manager.state.children.map((node) => node.route.id), [
      'tab-bar',
      'catalog-filter',
    ]);
    filters.closeFilter();
    expect(manager.state.equalsBy(catalog), isTrue);
    expect(
      manager.state.findByRoute(app.tabBar)?.children.lastOrNull?.route,
      app.catalogTab,
    );

    await tester.pumpWidget(
      ScopeProvider<AppContainerOutputScope>(
        holder: ScopeStateHolder(ScopeState.available(scope: _App(host))),
        child: const SizedBox.shrink(),
      ),
    );
    final context = tester.element(find.byType(SizedBox));
    manager.push(const YxRoute(id: 'search'));
    SiteLink.tryParse('aniliberty.top/anime/releases/one-piece')?.open(context);
    expect(manager.state.children.map((node) => node.route.id), [
      'tab-bar',
      'release',
    ]);
    manager.pop();
    expect(manager.state.equalsBy(catalog), isTrue);
  });
}

class _App extends Fake
    implements AppContainerOutputScope, NavigationContainerOutputScope {
  @override
  final ModuleNavigationContainer moduleNavigationContainer;
  _App(this.moduleNavigationContainer);

  @override
  NavigationContainerOutputScope get navigationScope => this;
}
