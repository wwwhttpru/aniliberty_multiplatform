import 'package:aniliberty_multiplatform/src/common/widget/open_external_link.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'account_fixture.dart';

void main() {
  late AccountFixture fixture;
  setUp(() async {
    fixture = AccountFixture();
    addTearDown(fixture.dispose);
    await fixture.init();
    await fixture.login();
  });

  test(
    'collection ids use ordered pairs, including abandoned releases',
    () async {
      fixture.response = [
        [1, 'WATCHED'],
        [2, 'ABANDONED'],
      ];
      expect(await fixture.library.collections(), {
        1: CollectionStatus.watched,
        2: CollectionStatus.abandoned,
      });
    },
  );

  test(
    'moving a release writes the selected status in one operation',
    () async {
      await fixture.library.setCollection(5, CollectionStatus.postponed);
      expect(fixture.requests.singleOrNull?.data, [
        {'release_id': 5, 'type_of_collection': 'POSTPONED'},
      ]);
    },
  );

  test('removing a favorite sends a DELETE with the release id', () async {
    await fixture.library.setFavorite(8, enabled: false);
    final request = fixture.requests.singleOrNull;
    expect(request?.method, 'DELETE');
    expect(request?.path, '/accounts/users/me/favorites');
    expect(request?.data, [
      {'release_id': 8},
    ]);
  });

  test('a library bound to an old session cannot mutate a new one', () async {
    final old = fixture.library;
    await fixture.auth.deleteToken(session: fixture.auth.session);
    await fixture.login();
    await expectLater(old.setScore(5, 8), throwsA(isA<DioException>()));
    expect(fixture.requests, isEmpty);
  });

  test(
    'a personal list retains metadata and episodes in playback order',
    () async {
      fixture.response = {
        'data': [
          {
            'id': 42,
            'alias': 'episode-list',
            'name': {'main': 'Release'},
            'year': 2026,
            'is_ongoing': true,
            'episodes_total': 12,
            'age_rating': {'label': '12+'},
            'type': {'description': 'TV'},
            'genres': [
              {'name': 'Adventure'},
            ],
            'episodes': [
              {'id': 'second', 'ordinal': 2, 'duration': 60},
              {'id': 'first', 'ordinal': 1.5, 'duration': 58},
              {'id': 'missing-duration', 'ordinal': 3},
            ],
          },
          {'release_id': 3, 'release': null},
        ],
        'meta': {
          'pagination': {'total_pages': 1, 'total': 2},
        },
      };
      final page = await fixture.library.load(
        LibrarySection.favorites,
        page: 1,
      );
      final item = page.items.firstOrNull;
      expect(item?.ageRating, '12+');
      expect(item?.genres, ['Adventure']);
      expect(item?.format, 'TV');
      expect(item?.episodesTotal, 12);
      expect(item?.isOngoing, isTrue);
      expect(item?.episodes.map((e) => e.id), ['first', 'second']);
      expect(item?.episodes.firstOrNull?.duration, const Duration(seconds: 58));
      expect(page.items.lastOrNull?.alias, isNull);
    },
  );

  test('filters preserve pagination and serialize multiple genres', () async {
    fixture.response = {
      'data': <Object?>[],
      'meta': {
        'pagination': {'total_pages': 3, 'total': 49},
      },
    };
    final page = await fixture.library.load(
      LibrarySection.collections,
      page: 2,
      status: CollectionStatus.watching,
      search: ' abc ',
      filters: const {
        LibraryFilter.genres: {'1', '3'},
      },
    );
    expect(page.pages, 3);
    expect(fixture.requests.singleOrNull?.queryParameters, {
      'page': 2,
      'limit': 20,
      'type_of_collection': 'WATCHING',
      'f[search]': 'abc',
      'f[genres]': '1,3',
    });
  });

  test('a null score is distinct from a malformed response', () async {
    fixture.response = {'score': null};
    expect(await fixture.library.score(5), isNull);
    fixture.response = {'score': 'bad'};
    await expectLater(fixture.library.score(5), throwsFormatException);
  });

  test('a rating must be confirmed for the requested release', () async {
    fixture.response = {'release_id': 5, 'score': 8};
    await fixture.library.setScore(5, 8);
    await expectLater(fixture.library.setScore(5, 7), throwsFormatException);
    await expectLater(fixture.library.setScore(6, 8), throwsFormatException);
    fixture.response = {'release_id': 5, 'score': null};
    await fixture.library.setScore(5, null);
    expect(fixture.requests.lastOrNull?.method, 'DELETE');
  });

  test('push device list tolerates unknown browser and platform', () async {
    fixture.response = [
      {
        'browser': null,
        'platform': null,
        'is_standalone': false,
        'is_active': true,
        'created_at': '2026-12-28T09:00:00Z',
      },
    ];
    final device = (await fixture.library.devices()).singleOrNull;
    expect(device?.active, isTrue);
    expect(device?.browser, isNull);
    expect(
      fixture.requests.singleOrNull?.path,
      endsWith('/notifications/subscriptions'),
    );
    expect(
      fixture.requests.singleOrNull?.headers.containsKey('Origin'),
      isFalse,
    );
  });

  test('notification origin denial leaves the session intact', () async {
    fixture.status = 403;
    await expectLater(
      fixture.library.setSubscription(4, enabled: true),
      throwsA(isA<NotificationOriginRequired>()),
    );
    expect(fixture.auth.currentToken, isNotNull);
  });

  test('only explicit torrent actions allow magnet links', () {
    final magnet = Uri.parse('magnet:?xt=urn:btih:example');
    expect(isSupportedLink(magnet), isFalse);
    expect(isSupportedLink(magnet, allowMagnet: true), isTrue);
    expect(isSupportedLink(Uri.parse('javascript:alert(1)')), isFalse);
    expect(isSupportedLink(Uri.parse('https://www.aniliberty.top/')), isTrue);
  });
}
