import 'dart:async';

import 'package:aniliberty_multiplatform/src/common/widget/open_external_link.dart';
import 'package:aniliberty_multiplatform/src/features/app/router/app_route.dart';
import 'package:aniliberty_multiplatform/src/features/app/router/app_state_serialization.dart';
import 'package:aniliberty_multiplatform/src/features/app/widget/scope/app_scope.dart';
import 'package:aniliberty_multiplatform/src/features/auth/router/auth_route.dart';
import 'package:aniliberty_multiplatform/src/features/auth/widget/scope/auth_scope.dart';
import 'package:aniliberty_multiplatform/src/features/release/router/release_route.dart';
import 'package:aniliberty_multiplatform/src/features/search/router/search_route.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/router/video_content_route.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/router/video_player_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_navigation/yx_navigation.dart';

/// Explicit in-app entry points share the same route mapping as the platform.
@immutable
final class SiteLink {
  final bool isExternal;
  final void Function(BuildContext) open;
  const SiteLink._({required this.isExternal, required this.open});

  static final _bareHost = RegExp(
    r'^(www\.)?aniliberty\.top(/|$)',
    caseSensitive: false,
  );

  /// Distinguish pasted URLs from titles before sending a search request.
  static bool looksLikeLink(String value) {
    final text = value.trim();
    return text.startsWith('/') ||
        text.contains('://') ||
        _bareHost.hasMatch(text);
  }

  static SiteLink? tryParse(String value) {
    final text = value.trim();
    if (!looksLikeLink(text)) return null;
    final uri = Uri.tryParse(_bareHost.hasMatch(text) ? 'https://$text' : text);
    if (uri == null || !AppStateSerialization.isSiteUri(uri)) return null;
    final target = AppStateSerialization.siteNode(uri);
    if (target != null) {
      return SiteLink._(
        isExternal: false,
        open: (context) {
          final guestOnly = const AuthRoute().guestOnlyRoutes.contains(
            target.children.lastOrNull?.route,
          );
          if (guestOnly &&
              AuthScope.authSMOf(
                context,
                listen: false,
              ).state.isAuthenticated) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Вы уже вошли в аккаунт')),
            );
            return;
          }
          final navigation = AppScope.navigationScopeOf(context, listen: false);
          navigation.moduleNavigationContainer.navigationController.mutate(
            (current) => _openFrom(current, target),
          );
        },
      );
    }

    // Only open browser-only pages in response to an explicit user gesture.
    if (uri.path != '/auth/registration') return null;
    final link = Uri.https('www.aniliberty.top', '/auth/registration');
    return SiteLink._(
      isExternal: true,
      open: (context) => unawaited(openExternalLink(context, link)),
    );
  }

  // An in-app detail link should pop back to the user's previous list.
  // A link delivered at startup has no stack and uses the full target tree.
  static RouteNode _openFrom(MutableRouteNode current, RouteNode target) {
    final page = target.children.lastOrNull;
    if (page == null || page.route == const AppRoute().tabBar) return target;
    const player = VideoPlayerRoute();
    final transient = {
      const SearchRoute().search,
      player.video,
      player.settings,
      ...const AuthRoute().unauthenticatedRoutes,
    };
    current.children.removeWhere((node) => transient.contains(node.route));
    final top = current.children.lastOrNull;
    if (top == null) return target;
    if (top.equalsBy(page)) return current;
    final archive =
        page.route == const VideoContentRoute().videoContent ||
        page.route == const ReleaseRoute().torrents;
    if (archive && top.route == page.route) current.removeLast();
    current.add(page);
    return current;
  }
}
