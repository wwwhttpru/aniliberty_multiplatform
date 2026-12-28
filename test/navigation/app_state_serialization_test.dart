import 'package:aniliberty_multiplatform/src/features/app/router/app_navigation_module.dart';
import 'package:aniliberty_multiplatform/src/features/app/router/app_route.dart';
import 'package:aniliberty_multiplatform/src/features/app/router/site_link.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yx_navigation/yx_navigation.dart';
import 'package:yx_navigation_flutter/yx_navigation_flutter.dart';

void main() {
  final codec = const AppNavigationModule().routeSerialization;
  const app = AppRoute();
  const episode = 'a3904bbe-d4d0-4882-994e-312473482d70';
  const paths = {
    '/': 'feed',
    '/apps': 'project-apps',
    '/rules': 'project-rules',
    '/support': 'project-support',
    '/anime/catalog': 'catalog-release',
    '/anime/schedule/': 'schedule-week',
    '/anime/franchises': 'franchises',
    '/anime/genres': 'genres',
    '/anime/genres/9/releases': 'genre-releases',
    '/anime/releases/latest': 'releases-latest-all',
    '/anime/releases/one-piece': 'release',
    '/anime/releases/123': 'release',
    '/anime/torrents': 'torrents',
    '/anime/video/episode/$episode': 'video',
    '/anime/video/queue/$episode': 'video',
    '/media/videos/latest': 'video-content',
    '/auth/login': 'login',
    '/auth/password/forget': 'forgetPassword',
    '/settings': 'general-settings',
    '/settings/site': 'general-settings',
    '/together': 'together',
    '/together/5HG9Q': 'together',
    '/me/profile': 'profile',
    '/me/history': 'history',
    '/me/collections': 'library-collections',
    '/me/favorites': 'library-favorites',
    '/settings/notifications': 'library-notifications',
    '/auth/registration/verify': 'verify-email',
    '/auth/otp/link-device': 'link-device',
    '/auth/password/reset': 'resetPassword',
    '/settings/account': 'account-settings',
    '/settings/sessions': 'account-settings',
  };

  for (final entry in paths.entries) {
    test('opens and restores ${entry.key}', () {
      final state = codec.parse(
        Uri.parse('https://www.aniliberty.top${entry.key}'),
      );
      expect(state.route, app.root);
      expect(
        state.findByRoute(app.tabBar)?.children.map((tab) => tab.route),
        unorderedEquals(app.allTabs),
      );
      var active = state;
      while (active.children.isNotEmpty) {
        final child = active.children.lastOrNull;
        if (child == null) break;
        active = child;
      }
      expect(active.route.id, entry.value);
      expect(codec.parse(codec.convert(state)).equalsBy(state), isTrue);
    });
  }

  for (final path in [
    '/anime/catalog',
    '/anime/franchises',
    '/anime/genres/9/releases',
    '/anime/releases/latest',
    '/anime/torrents',
    '/media/videos/latest',
  ]) {
    test('preserves only valid paging arguments on $path', () {
      for (final raw in ['2', '1', '0', '-5', '0002', '99999999', 'a', '1.2']) {
        final state = codec.parse(Uri.parse('$path?page=$raw&junk=x'));
        final restored = codec.parse(codec.convert(state));
        final route = YxRoute(id: ArgumentError.checkNotNull(paths[path]));
        expect(restored.findByRoute(route)?.arguments, {
          if (path.contains('/genres/')) 'genre-id': '9',
          if (raw == '2') 'page': '2',
        });
      }
    });
  }

  test('browser history preserves literal punctuation in a search', () {
    const title = r"Ночь ($5) / K-On! O'Neil &?+%.";
    final state = codec.parse(
      Uri.https('www.aniliberty.top', '/anime/catalog', {
        'search': title,
        'genres': '24,8',
        'page': '2',
        'junk': 'xxx',
      }),
    );
    final restored = codec.parse(Uri.parse(codec.convert(state).toString()));
    expect(
      restored.findByRoute(app.catalogTab)?.children.lastOrNull?.arguments,
      {
        'search': title,
        'genres': '24,8',
        'page': '2',
      },
    );
  });

  test('a comments anchor opens discussion for the same release', () {
    final state = codec.parse(Uri.parse('/anime/releases/fool-night#comments'));
    final restored = codec.parse(codec.convert(state));
    expect(restored.children.lastOrNull?.arguments, {
      'alias_or_id': 'fool-night',
      'section': 'comments',
    });
  });

  test('personal links restore the correct list, filters and search', () {
    Map<String, String>? arguments(String path) {
      final node = codec.parse(Uri.parse(path));
      return codec.parse(codec.convert(node)).children.lastOrNull?.arguments;
    }

    expect(arguments('/me/history?status=watched&period=week&page=2&extra=1'), {
      'status': 'watched',
      'period': 'week',
      'page': '2',
    });
    expect(
      arguments('/me/collections?collection=WATCHING&search=Тест+(1)&genres=7'),
      {
        'collection': 'watching',
        'search': 'Тест (1)',
      },
    );
    expect(arguments('/me/favorites?types=TV&genres=7,9&collection=watched'), {
      'types': 'TV',
      'genres': '7,9',
    });
    expect(arguments('/auth/otp/link-device?code=example'), isEmpty);
    expect(arguments('/auth/password/reset?token=example'), isEmpty);
  });

  test('old filter links restore above the catalog and its tab scaffold', () {
    final target = codec.parse(Uri.parse('/anime/catalog')).toMutable();
    const sheet = YxRoute(id: 'catalog-filter');
    target.findByRoute(app.catalogTab)?.add(sheet.toNode());
    final restored = codec.parse(codec.convert(target));
    expect(restored.children.lastOrNull?.route, sheet);
    expect(restored.findByRoute(app.catalogTab)?.findByRoute(sheet), isNull);
    expect(codec.parse(codec.convert(restored)).equalsBy(restored), isTrue);
  });

  test('website parameters cannot replace validated route arguments', () {
    final release = codec.parse(
      Uri.parse(
        '/anime/releases/fool-night?alias_or_id=other#/root/.settings',
      ),
    );
    final genre = codec.parse(Uri.parse('/anime/genres/9/releases?genre-id=0'));
    final video = codec.parse(
      Uri.parse('https://aniliberty.top/anime/video/episode/$episode'),
    );
    expect(release.children.lastOrNull?.arguments, {
      'alias_or_id': 'fool-night',
    });
    expect(genre.findByRoute(app.feedTab)?.children.lastOrNull?.arguments, {
      'genre-id': '9',
    });
    expect(video.children.lastOrNull?.arguments, {'episode_id': episode});
  });

  test('browser-only destinations require a user gesture', () {
    for (final path in [
      '/auth/registration',
    ]) {
      expect(SiteLink.tryParse(path)?.isExternal, isTrue);
      expect(
        SiteLink.tryParse('https://www.aniliberty.top$path')?.isExternal,
        isTrue,
      );
      expect(() => codec.parse(Uri.parse(path)), throwsFormatException);
    }
    expect(SiteLink.tryParse('/settings/account')?.isExternal, isFalse);
  });

  test('rejects invalid URLs and unsupported external links', () {
    for (final value in [
      '/together/U145X',
      '/together/123456',
      '/anime/genres/0/releases',
      '/anime/genres/-1/releases',
      '/anime/genres/0x42/releases',
      '/anime/video/episode/',
      '/anime/video/episode/a%2Fb',
      '/anime/releases/%2F',
      '/anime/releases/%FF',
      '/anime/releases/a%20b',
      'https://other.example/anime/releases/x',
      'https://www.aniliberty.top.example/anime/catalog',
      'https://test@www.aniliberty.top/anime/catalog',
      '//www.aniliberty.top/anime/catalog',
      'https://other.example/settings/sessions',
      '/anime/unknown',
      'one piece',
    ]) {
      expect(SiteLink.tryParse(value), isNull, reason: value);
    }
  });

  test(
    'parser preserves the current screen on broken links or invalid outlets',
    () async {
      final home = codec.parse(Uri.parse('/'));
      final current = codec.parse(Uri.parse('/anime/schedule'));
      final manager = RouteNodeStateManager(routeNode: current);
      addTearDown(manager.close);
      final parser = YxRouteInformationParser(
        stateManager: manager,
        serialization: codec,
        fallbackBuilder: const RouteInformationParserFallbackBuilderImpl(),
      );
      for (final uri in [
        Uri.parse('/anime/genres/broken/releases'),
        Uri.parse('#/root/.tab-bar/..more-tab/..feed-tab'),
        for (final id in [
          'video',
          'release',
          'genre-releases',
          'catalog-filter',
          'unknown',
        ])
          codec.convert(home.toMutable()..add(YxRoute(id: id).toNode())),
      ]) {
        final node = await parser.parseRouteInformation(
          RouteInformation(uri: uri),
        );
        expect(node.equalsBy(current), isTrue, reason: uri.toString());
      }
    },
  );
}
