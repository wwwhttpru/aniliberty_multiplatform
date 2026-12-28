import 'package:aniliberty_multiplatform/src/features/app/widget/scope/app_scope.dart';
import 'package:flutter/widgets.dart';
import 'package:yx_navigation/yx_navigation.dart';

/// Reset the visible route only. Keep filters and unrelated tab histories.
void goToFirstPage(BuildContext context, YxRoute route) {
  final navigation = AppScope.navigationScopeOf(context, listen: false);
  navigation.moduleNavigationContainer.navigationController.mutate((root) {
    var node = root;
    while (node.children.isNotEmpty) {
      final child = node.children.lastOrNull;
      if (child == null) break;
      node = child;
    }
    if (node.route == route) node.arguments.remove('page');
    return root;
  });
}
