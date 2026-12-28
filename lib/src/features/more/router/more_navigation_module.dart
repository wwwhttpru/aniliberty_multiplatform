import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/app/widget/scope/app_scope.dart';
import 'package:aniliberty_multiplatform/src/features/history/widget/history_screen.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/library_screen.dart';
import 'package:aniliberty_multiplatform/src/features/more/router/more_route.dart';
import 'package:aniliberty_multiplatform/src/features/more/widget/component/project_section.dart';
import 'package:aniliberty_multiplatform/src/features/more/widget/profile_screen.dart';
import 'package:aniliberty_multiplatform/src/features/more/widget/widget.dart';
import 'package:aniliberty_multiplatform/src/features/profile/widget/account_settings_screen.dart';
import 'package:aniliberty_multiplatform/src/features/queue/widget/queue_screen.dart';
import 'package:aniliberty_multiplatform/src/features/together/widget/party_screen.dart';
import 'package:yx_navigation/yx_navigation.dart';
import 'package:yx_navigation_flutter/yx_navigation_flutter.dart';

/// {@template more_navigation_module}
/// Navigation module for more feature.
/// {@endtemplate}
///
/// Registers routes for more screens such as profile.
class MoreNavigationModule implements NavigationModule {
  /// {@macro more_route}
  final MoreRoute _route;

  @override
  String get name => 'more';

  @override
  Iterable<RouteDeclaration> get declarations => [
    RouteBuilderDeclaration(
      route: _route.moreTab,
      routeBuilder: RouteBuilder.outlet(
        outletBuilder: (context, routeNode, outlet) => MoreScope(
          child: outlet,
        ),
      ),
    ),
    RouteBuilderDeclaration(
      route: _route.together,
      routeBuilder: RouteBuilder.widget(
        builder: (_, node) => PartyScreen(code: node.arguments['room']),
      ),
    ),
    RouteBuilderDeclaration(
      route: _route.queue,
      routeBuilder: RouteBuilder.widget(builder: (_, _) => const QueueScreen()),
    ),
    RouteBuilderDeclaration(
      route: _route.accountSettings,
      routeBuilder: RouteBuilder.widget(
        builder: (_, node) => AccountSettingsScreen(
          section:
              AccountSection.values
                  .where((item) => item.name == node.arguments['section'])
                  .firstOrNull ??
              AccountSection.account,
        ),
      ),
    ),
    RouteBuilderDeclaration(
      route: _route.history,
      routeBuilder: RouteBuilder.widget(
        builder: (_, node) => HistoryScreen(arguments: node.arguments),
      ),
    ),
    RouteBuilderDeclaration(
      route: _route.profile,
      routeBuilder: RouteBuilder.widget(
        builder: (_, _) => const ProfileScreen(),
      ),
    ),
    for (final page in ProjectPage.values)
      RouteBuilderDeclaration(
        route: _route.project(page),
        routeBuilder: RouteBuilder.widget(
          builder: (_, _) => ProjectScreen(page: page),
        ),
      ),
    for (final section in LibrarySection.values)
      RouteBuilderDeclaration(
        route: _route.library(section),
        routeBuilder: RouteBuilder.widget(
          builder: (context, node) => LibraryScreen(
            section: section,
            arguments: node.arguments,
            onArgumentsChanged: (arguments) {
              final navigation = AppScope.navigationScopeOf(
                context,
                listen: false,
              );
              navigation.moduleNavigationContainer.navigationController.mutate((
                root,
              ) {
                final current = root.children.lastOrNull;
                if (current?.route == node.route) {
                  current?.setArguments(arguments);
                }
                return root;
              });
            },
          ),
        ),
      ),
    RouteBuilderDeclaration(
      route: _route.more,
      routeBuilder: RouteBuilder.widget(
        builder: (context, routeNode) => const MoreScreen(),
      ),
    ),
  ];

  @override
  Iterable<RouteNodeGuard> get guards => [
    InitializeSchemaNodeGuard(
      route: _route.moreTab,
      builder: (node) {
        node.add(_route.more.toNode());
        return node;
      },
    ),
  ];

  const MoreNavigationModule({
    required this._route,
  });
}
