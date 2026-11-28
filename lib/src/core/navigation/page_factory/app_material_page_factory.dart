import 'package:material_ui/material_ui.dart';
import 'package:yx_navigation/yx_navigation.dart';
import 'package:yx_navigation_flutter/yx_navigation_flutter.dart';

/// Creates YX pages that use the application's standalone Material theme and
/// platform transitions.
final class AppMaterialPageFactory<T> implements PageFactory<T> {
  const AppMaterialPageFactory({this.fullscreenDialog = false});

  final bool fullscreenDialog;

  @override
  Page<T> call(
    BuildContext context,
    RouteNode routeNode,
    LocalKey key,
    Widget child,
  ) => MaterialPage<T>(
    key: key,
    name: routeNode.route.id,
    arguments: routeNode.arguments,
    fullscreenDialog: fullscreenDialog,
    child: child,
  );
}
