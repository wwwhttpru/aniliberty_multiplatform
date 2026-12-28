import 'package:aniliberty_multiplatform/src/common/site_page.dart';
import 'package:aniliberty_multiplatform/src/features/app/router/app_route.dart';
import 'package:aniliberty_multiplatform/src/features/app_status/router/app_status_route.dart';
import 'package:aniliberty_multiplatform/src/features/auth/router/auth_route.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/domain/entity/catalog_link.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/router/catalog_route.dart';
import 'package:aniliberty_multiplatform/src/features/feed/router/feed_route.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/router/franchises_route.dart';
import 'package:aniliberty_multiplatform/src/features/genres/router/genres_route.dart';
import 'package:aniliberty_multiplatform/src/features/history/domain/playback_history.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library_link.dart';
import 'package:aniliberty_multiplatform/src/features/more/router/more_route.dart';
import 'package:aniliberty_multiplatform/src/features/release/router/release_route.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/router/schedule_route.dart';
import 'package:aniliberty_multiplatform/src/features/search/router/search_route.dart';
import 'package:aniliberty_multiplatform/src/features/settings/router/settings_route.dart';
import 'package:aniliberty_multiplatform/src/features/together/domain/watch_party.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/router/video_content_route.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/router/video_player_route.dart';
import 'package:yx_navigation/yx_navigation.dart';

/// Accept website paths on entry and preserve the complete tab history in
/// the existing fragment format when Flutter reports its state to the browser.
final class AppStateSerialization implements PlatformStateSerialization {
  static const _history = PrettyUriStateSerialization();
  static const _app = AppRoute();
  static const _auth = AuthRoute();
  static const _genres = GenresRoute();
  static const _franchises = FranchisesRoute();
  static const _releases = ReleaseRoute();
  static const _player = VideoPlayerRoute();
  static const _videos = VideoContentRoute();
  static const _schedule = ScheduleRoute();
  static const _settings = SettingsRoute();
  static final _feed = FeedRoute(feedTab: _app.feedTab);
  static final _catalog = CatalogRoute(catalogTab: _app.catalogTab);
  static final _more = MoreRoute(moreTab: _app.moreTab);
  static final _identifier = RegExp(r'^[a-zA-Z0-9_-]+$');

  const AppStateSerialization();

  @override
  Uri convert(RouteNode node) =>
      _history.convert(_mapSearch(node, Uri.encodeQueryComponent));

  // Squid uses apostrophes and opening parentheses as path escape codes.
  // Escape free text separately so a title such as "K-On! (TV)" survives Back.
  static RouteNode _mapSearch(RouteNode state, String Function(String) map) {
    if (state.find((node) => node.arguments.containsKey('search')) == null) {
      return state;
    }
    final root = state.toImmutable().toMutable()
      ..traverse((node) {
        final search = node.arguments['search'];
        if (search != null) node.arguments['search'] = map(search);
        return false;
      });
    return root.toImmutable();
  }

  @override
  RouteNode parse(Uri data) {
    if (!data.hasAuthority &&
        !data.hasScheme &&
        (data.path.isEmpty || data.path == '/') &&
        data.fragment.startsWith('/root')) {
      final state = _restoreFilter(
        _mapSearch(_history.parse(data), Uri.decodeQueryComponent),
      );
      if (_isValidHistory(state)) return state;
      throw const FormatException('Invalid navigation history');
    }
    final target = siteNode(data);
    if (target != null) return target;
    // The host parser falls back to the current state on invalid input.
    throw const FormatException('Unsupported route');
  }

  /// Accept only local paths and links to the official website. Never use a
  /// URL fragment from another host as an application navigation tree.
  static bool isSiteUri(Uri uri) {
    if (!uri.hasScheme && !uri.hasAuthority) return uri.hasAbsolutePath;
    return uri.scheme == 'https' &&
        !uri.hasPort &&
        uri.userInfo.isEmpty &&
        const {'aniliberty.top', 'www.aniliberty.top'}.contains(uri.host);
  }

  static RouteNode? siteNode(Uri uri) {
    if (!isSiteUri(uri)) return null;
    final List<String> segments;
    final Map<String, String> query;
    try {
      segments = uri.pathSegments;
      query = uri.queryParameters;
    } on FormatException {
      return null;
    }
    final page = sitePage(query);
    final pagination = <String, String>{if (page > 1) 'page': '$page'};
    final path = segments.lastOrNull == ''
        ? segments.take(segments.length - 1).toList()
        : segments;
    return switch (path) {
      [] => _tree(),
      ['apps'] => _project(ProjectPage.apps),
      ['rules'] => _project(ProjectPage.rules),
      ['support'] => _project(ProjectPage.support),
      ['anime', 'catalog'] => _tree(
        active: _app.catalogTab,
        catalogArguments: CatalogLink.parse(query).arguments,
      ),
      ['anime', 'schedule'] => _tree(feed: _schedule.scheduleWeek.toNode()),
      ['anime', 'genres'] => _tree(feed: _genres.genres.toNode()),
      ['anime', 'genres', final id, 'releases'] when _genreId(id) => _tree(
        feed: _genres.genreReleases.toNode(
          arguments: {_genres.genreId: id, ...pagination},
        ),
      ),
      ['anime', 'franchises'] => _tree(
        feed: _franchises.franchises.toNode(arguments: pagination),
      ),
      ['anime', 'releases', 'latest'] => _tree(
        feed: _releases.releaseLatestAll.toNode(arguments: pagination),
      ),
      ['anime', 'releases', final alias] when _identifier.hasMatch(alias) =>
        _tree(
          page: _releases.release.toNode(
            arguments: {
              _releases.releaseAliasOrId: alias,
              if (uri.fragment == _releases.comments)
                _releases.section: _releases.comments,
            },
          ),
        ),
      ['anime', 'torrents'] => _tree(
        page: _releases.torrents.toNode(arguments: pagination),
      ),
      ['anime', 'video', 'queue', final id] when _identifier.hasMatch(id) =>
        _tree(
          page: _player.video.toNode(
            arguments: {
              _player.episodeId: id,
              _player.queue: 'true',
            },
          ),
        ),
      ['anime', 'video', 'episode', final id] when _identifier.hasMatch(id) =>
        _tree(page: _player.video.toNode(arguments: {_player.episodeId: id})),
      ['media', 'videos', 'latest'] => _tree(
        page: _videos.videoContent.toNode(arguments: pagination),
      ),
      ['together'] => _tree(
        active: _app.moreTab,
        page: _more.together.toNode(),
      ),
      ['together', final code] when roomCode(code) != null => _tree(
        active: _app.moreTab,
        page: _more.together.toNode(arguments: {'room': roomCode(code) ?? ''}),
      ),
      ['me', 'favorites'] => _library(LibrarySection.favorites, query),
      ['me', 'collections'] => _library(LibrarySection.collections, query),
      ['settings', 'notifications'] => _library(
        LibrarySection.notifications,
        query,
      ),
      ['me', 'history'] => _tree(
        active: _app.moreTab,
        page: _more.history.toNode(
          arguments: {
            ...pagination,
            for (final period in HistoryPeriod.values)
              if (period.name == query['period']) 'period': period.name,
            if (query['status'] case 'watched' || 'unwatched')
              'status': query['status'] ?? '',
          },
        ),
      ),
      ['auth', 'registration', 'verify'] => _tree(
        page: _auth.verifyEmail.toNode(),
      ),
      ['auth', 'password', 'reset'] => _tree(
        page: _auth.resetPassword.toNode(),
      ),
      ['auth', 'otp', 'link-device'] => _tree(page: _auth.linkDevice.toNode()),
      ['auth', 'login'] => _tree(page: _auth.login.toNode()),
      ['auth', 'password', 'forget'] => _tree(
        page: _auth.forgetPassword.toNode(),
      ),
      ['settings'] || ['settings', 'site'] => _tree(
        active: _app.moreTab,
        more: _settings.generalSettings.toNode(),
      ),
      ['settings', final section]
          when section == 'account' || section == 'sessions' =>
        _tree(
          active: _app.moreTab,
          page: _more.accountSettings.toNode(arguments: {'section': section}),
        ),
      ['me', 'profile'] => _tree(
        active: _app.moreTab,
        page: _more.profile.toNode(),
      ),
      _ => null,
    };
  }

  static RouteNode _project(ProjectPage page) => _tree(
    active: _app.moreTab,
    page: _more.project(page).toNode(),
  );

  static RouteNode _library(
    LibrarySection section,
    Map<String, String> query,
  ) => _tree(
    active: _app.moreTab,
    page: _more
        .library(section)
        .toNode(arguments: LibraryLink.parse(section, query).arguments),
  );

  static bool _genreId(String value) =>
      _genres.getGenreIdFromMap({_genres.genreId: value}) != null;

  // Outlets need their base screen underneath a detail page for Back to work.
  // Indexed navigation keeps the active tab last in the child list.
  static RouteNode _tree({
    YxRoute? active,
    Map<String, String> catalogArguments = const {},
    RouteNode? feed,
    RouteNode? more,
    RouteNode? page,
  }) {
    final tabs = [
      _app.moreTab.toNode(children: [_more.more.toNode(), ?more]),
      _app.catalogTab.toNode(
        children: [_catalog.catalogRelease.toNode(arguments: catalogArguments)],
      ),
      _app.feedTab.toNode(children: [_feed.feed.toNode(), ?feed]),
    ];
    if (active != null) {
      final selected = tabs.where((node) => node.route == active).firstOrNull;
      if (selected != null) {
        tabs
          ..remove(selected)
          ..add(selected);
      }
    }
    return _app.root.toNode(
      children: [
        _app.tabBar.toNode(children: tabs),
        ?page,
      ],
    );
  }

  // Restored pages must live under the outlet providing their feature scope.
  static final _tabScreens = {
    _app.feedTab: (
      base: _feed.feed,
      pages: {
        _schedule.scheduleWeek,
        _franchises.franchises,
        _franchises.franchise,
        _genres.genres,
        _genres.genreReleases,
        _releases.releaseLatestAll,
      },
    ),
    _app.catalogTab: (
      base: _catalog.catalogRelease,
      pages: <YxRoute>{},
    ),
    _app.moreTab: (
      base: _more.more,
      pages: {
        _settings.generalSettings,
        _settings.videoSettings,
        const AppStatusRoute().appStatus,
      },
    ),
  };

  static final _rootScreens = {
    _catalog.catalogFilter,
    ..._auth.unauthenticatedRoutes,
    _auth.linkDevice,
    _more.history,
    _more.queue,
    for (final page in ProjectPage.values) _more.project(page),
    _more.together,
    _more.accountSettings,
    _more.profile,
    for (final section in LibrarySection.values) _more.library(section),
    _player.video,
    _player.settings,
    _releases.release,
    _releases.torrents,
    _genres.genreReleases,
    _videos.videoContent,
    const SearchRoute().search,
  };

  // Older browser history placed the sheet inside the catalog outlet.
  static RouteNode _restoreFilter(RouteNode state) {
    final catalog = state.findByRoute(_app.catalogTab);
    if (catalog?.children.lastOrNull?.route != _catalog.catalogFilter) {
      return state;
    }
    final root = state.toMutable();
    root.findByRoute(_app.catalogTab)?.children.removeLast();
    if (root.children.firstOrNull?.children.lastOrNull?.route ==
        _app.catalogTab) {
      root.children.insert(1, _catalog.catalogFilter.toMutableNode());
    }
    return root.toImmutable();
  }

  static bool _isValidHistory(RouteNode root) {
    final bar = root.children.firstOrNull;
    if (root.route != _app.root || bar == null || bar.route != _app.tabBar) {
      return false;
    }
    if (root.findByRoute(_catalog.catalogFilter) != null &&
        bar.children.lastOrNull?.route != _app.catalogTab) {
      return false;
    }
    final remaining = _app.allTabs;
    for (final tab in bar.children) {
      final screens = _tabScreens[tab.route];
      if (!remaining.remove(tab.route) ||
          screens == null ||
          tab.children.firstOrNull?.route != screens.base ||
          (tab.children.firstOrNull?.children.isNotEmpty ?? false) ||
          !_validPages(tab.children.skip(1), screens.pages)) {
        return false;
      }
    }
    return remaining.isEmpty &&
        _validPages(root.children.skip(1), _rootScreens);
  }

  static bool _validPages(Iterable<RouteNode> pages, Set<YxRoute> allowed) {
    for (final page in pages) {
      final route = page.route;
      final args = page.arguments;
      if (!allowed.contains(route) || page.children.isNotEmpty) return false;
      final room = args['room'];
      if (route == _more.together && room != null && roomCode(room) != room) {
        return false;
      }
      if (route == _genres.genreReleases &&
          _genres.getGenreIdFromMap(args) == null) {
        return false;
      }
      if (route == _franchises.franchise &&
          _franchises.getFranchiseIDFromMap(args) == null) {
        return false;
      }
      if (route == _releases.release &&
          !_identifier.hasMatch(args[_releases.releaseAliasOrId] ?? '')) {
        return false;
      }
      if ((route == _player.video || route == _player.settings) &&
          _player.getEpisodeIDFromMap(args) == null) {
        return false;
      }
    }
    return true;
  }
}
