import 'package:aniliberty_multiplatform/src/common/site_page.dart';
import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/release/router/release_route.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/widget.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/widget/torrent_list.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_navigation/yx_navigation.dart';
import 'package:yx_navigation_flutter/yx_navigation_flutter.dart';

/// {@template releases_navigation_module}
/// Navigation module for releases feature.
///
/// Registers routes for release screens.
/// {@endtemplate}
@immutable
class ReleasesNavigationModule implements NavigationModule {
  /// {@macro release_route}
  final ReleaseRoute _route;

  @override
  String get name => 'releases';

  @override
  Iterable<RouteDeclaration> get declarations => [
    RouteBuilderDeclaration(
      route: _route.torrents,
      routeBuilder: RouteBuilder.widget(
        builder: (context, routeNode) => TorrentsScreen(
          initialPage: sitePage(routeNode.arguments),
        ),
      ),
    ),
    RouteBuilderDeclaration(
      route: _route.releaseLatestAll,
      routeBuilder: RouteBuilder.widget(
        builder: (context, routeNode) => ReleasesLatestAllScreen(
          initialPage: sitePage(routeNode.arguments),
        ),
      ),
    ),
    RouteBuilderDeclaration(
      route: _route.release,
      routeBuilder: RouteBuilder.widget(
        builder: (context, routeNode) {
          final value = _route.getAliasOrIDFromMap(routeNode.arguments);

          if (value == null) {
            return Scaffold(
              appBar: AppBar(),
              body: const Center(child: Text('Некорректная ссылка на релиз')),
            );
          }

          return ReleaseScope(
            aliasOrId: value,
            child: ReleaseScreen(
              showComments:
                  routeNode.arguments[_route.section] == _route.comments,
            ),
          );
        },
      ),
    ),
  ];

  @override
  Iterable<RouteNodeGuard> get guards => const [];

  /// {@macro releases_navigation_module}
  const ReleasesNavigationModule({
    required this._route,
  });
}
