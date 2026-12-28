import 'package:aniliberty_multiplatform/src/common/widget/page/modal_bottom_sheet_page.dart';
import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/router/catalog_route.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/widget/widget.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_navigation/yx_navigation.dart';
import 'package:yx_navigation_flutter/yx_navigation_flutter.dart'
    show PagesFactory, RouteBuilder, RouteBuilderDeclaration, RouteDeclaration;

/// {@template catalog_navigation_module}
/// Navigation module for catalog feature.
/// {@endtemplate}
///
/// Registers routes for catalog screens.
class CatalogNavigationModule implements NavigationModule {
  /// {@macro catalog_route}
  final CatalogRoute _route;

  @override
  String get name => 'catalog';

  @override
  Iterable<RouteDeclaration> get declarations => [
    RouteBuilderDeclaration(
      route: _route.catalogTab,
      routeBuilder: RouteBuilder.outlet(
        outletBuilder: (context, routeNode, outlet) => CatalogScope(
          child: outlet,
        ),
      ),
    ),
    RouteBuilderDeclaration(
      route: _route.catalogRelease,
      routeBuilder: RouteBuilder.widget(
        pageFactory: const PagesFactory<void>.custom(builder: _catalogPage),
        builder: (context, routeNode) =>
            CatalogReleaseScreen(arguments: routeNode.arguments),
      ),
    ),
    RouteBuilderDeclaration(
      route: _route.catalogFilter,
      routeBuilder: RouteBuilder.widget(
        pageFactory: const PagesFactory<void>.custom(
          builder: _filterPage,
        ),
        // The root sheet sits above the tab scaffold and its search button.
        // Reuse the app's catalog holder outside the nested catalog outlet.
        builder: (context, routeNode) =>
            const CatalogScope(child: CatalogFilterSheet()),
      ),
    ),
  ];

  // The default page key includes arguments. Keep keyboard focus while
  // committing debounced searches to the route.
  static Page<void> _catalogPage(
    BuildContext context,
    RouteNode routeNode,
    LocalKey key,
    Widget child,
  ) => MaterialPage<void>(
    key: ValueKey(routeNode.route.id),
    name: routeNode.route.id,
    arguments: routeNode.arguments,
    child: child,
  );

  static Page<void> _filterPage(
    BuildContext context,
    RouteNode routeNode,
    LocalKey key,
    Widget child,
  ) => ModalBottomSheetPage<void>(
    key: key,
    name: routeNode.route.id,
    arguments: routeNode.arguments,
    isScrollControlled: true,
    showDragHandle: true,
    child: child,
  );

  @override
  Iterable<RouteNodeGuard> get guards => [
    InitializeSchemaNodeGuard(
      route: _route.catalogTab,
      builder: (node) {
        node.add(_route.catalogRelease.toNode());
        return node;
      },
    ),
  ];

  /// {@macro catalog_navigation_module}
  const CatalogNavigationModule({
    required this._route,
  });
}
