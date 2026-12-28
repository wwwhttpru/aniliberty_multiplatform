import 'package:aniliberty_multiplatform/src/common/site_page.dart';
import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/router/franchises_route.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/widget.dart';
import 'package:flutter/widgets.dart';
import 'package:yx_navigation/yx_navigation.dart';
import 'package:yx_navigation_flutter/yx_navigation_flutter.dart';

/// {@template franchises_navigation_module}
/// Navigation module for the franchises feature.
///
/// Registers routes for the franchises list and franchise detail screens.
/// {@endtemplate}
@immutable
class FranchisesNavigationModule implements NavigationModule {
  /// {@macro franchises_route}
  final FranchisesRoute _route;

  @override
  String get name => 'franchises';

  @override
  Iterable<RouteDeclaration> get declarations => [
    RouteBuilderDeclaration(
      route: _route.franchises,
      routeBuilder: RouteBuilder.widget(
        pageFactory: const PagesFactory<void>.custom(builder: _franchisesPage),
        builder: (context, routeNode) => FranchisesAllScreen(
          firstPage: sitePage(routeNode.arguments),
        ),
      ),
    ),
    RouteBuilderDeclaration(
      route: _route.franchise,
      routeBuilder: RouteBuilder.widget(
        builder: (context, routeNode) {
          final value = _route.getFranchiseIDFromMap(routeNode.arguments);

          if (value == null) {
            return const FranchisesAllScreen();
          }

          return FranchiseScope(
            franchiseId: value,
            child: const FranchiseScreen(),
          );
        },
      ),
    ),
  ];

  // Page arguments normally form part of the navigator key. Keep the local
  // search and filters mounted when moving back to the first page.
  static Page<void> _franchisesPage(
    BuildContext context,
    RouteNode node,
    LocalKey key,
    Widget child,
  ) => const AppMaterialPageFactory<void>()(
    context,
    node,
    ValueKey(node.route),
    child,
  );

  @override
  Iterable<RouteNodeGuard> get guards => const [];

  /// {@macro franchises_navigation_module}
  const FranchisesNavigationModule({
    required this._route,
  });
}
