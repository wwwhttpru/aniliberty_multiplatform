import 'package:aniliberty_multiplatform/src/features/app/router/app_route.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/domain/entity/catalog_link.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/router/catalog_route.dart';
import 'package:aniliberty_multiplatform/src/features/feed/router/feed_route.dart';
import 'package:aniliberty_multiplatform/src/features/more/router/more_route.dart';
import 'package:yx_navigation/yx_navigation.dart';

/// Open site catalog links while retaining the existing history format for
/// other screens and deep stacks in inactive tabs.
final class AppStateSerialization implements PlatformStateSerialization {
  static const _history = PrettyUriStateSerialization();
  static const _app = AppRoute();
  static const _path = '/anime/catalog';
  static final _catalog = CatalogRoute(catalogTab: _app.catalogTab);

  const AppStateSerialization();

  @override
  RouteNode parse(Uri data) {
    final local = !data.hasScheme && !data.hasAuthority;
    final official =
        data.scheme == 'https' &&
        data.userInfo.isEmpty &&
        !data.hasPort &&
        const {'www.aniliberty.top', 'aniliberty.top'}.contains(data.host);
    if ((local || official) && (data.path == _path || data.path == '$_path/')) {
      return _catalogTree(CatalogLink.parse(data.queryParameters).arguments);
    }
    if (!local) throw const FormatException('Unsupported external link');
    return _mapSearch(_history.parse(data), Uri.decodeQueryComponent);
  }

  @override
  Uri convert(RouteNode node) {
    final catalog = node.findByRoute(_catalog.catalogRelease);
    if (catalog != null && node.equalsBy(_catalogTree(catalog.arguments))) {
      return Uri(
        path: _path,
        queryParameters: catalog.arguments.isEmpty ? null : catalog.arguments,
      );
    }
    return _history.convert(_mapSearch(node, Uri.encodeQueryComponent));
  }

  // The indexed router selects the last tab.
  static RouteNode _catalogTree(Map<String, String> arguments) =>
      _app.root.toNode(
        children: [
          _app.tabBar.toNode(
            children: [
              _app.moreTab.toNode(
                children: [MoreRoute(moreTab: _app.moreTab).more.toNode()],
              ),
              _app.feedTab.toNode(
                children: [FeedRoute(feedTab: _app.feedTab).feed.toNode()],
              ),
              _app.catalogTab.toNode(
                children: [
                  _catalog.catalogRelease.toNode(arguments: arguments),
                ],
              ),
            ],
          ),
        ],
      );

  // Escape free text separately from the navigation fragment syntax.
  static RouteNode _mapSearch(RouteNode node, String Function(String) map) {
    final search = node
        .findByRoute(_catalog.catalogRelease)
        ?.arguments['search'];
    if (search == null) return node;
    final copy = node.toImmutable().toMutable();
    copy.findByRoute(_catalog.catalogRelease)?.arguments['search'] = map(
      search,
    );
    return copy.toImmutable();
  }
}
