import 'package:aniliberty_multiplatform/src/features/history/data/history_repository.dart';
import 'package:aniliberty_multiplatform/src/features/history/domain/playback_history.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'account_fixture.dart';

Future<void> _record(
  HistorySession history, {
  String id = 'ep',
  bool completed = false,
}) => history.record(
  episodeId: id,
  releaseAlias: 'example',
  releaseName: 'Example',
  ordinal: 1.5,
  position: const Duration(milliseconds: 12500),
  duration: const Duration(minutes: 24),
  completed: completed,
);

void main() {
  late AccountFixture fixture;
  setUp(() async {
    fixture = AccountFixture();
    addTearDown(fixture.dispose);
    await fixture.init();
  });

  test('damaged local data preserves good entries and future writes', () async {
    final session = fixture.history.create();
    fixture.guest.value = '{';
    await _record(session);
    fixture.guest.value = fixture.guest.value?.replaceFirst('[', '[null,{},');
    await _record(session, id: 'second');
    expect((await session.progress('example')).keys, ['second', 'ep']);
    expect(fixture.requests, isEmpty);
  });

  test('guest resumes with subsecond precision after reopening', () async {
    await _record(fixture.history.create());
    expect(
      await fixture.history.create().resumePosition('ep'),
      const Duration(milliseconds: 12500),
    );
    expect(fixture.requests, isEmpty);
  });

  test('concurrent guest checkpoints serialize and deduplicate', () async {
    final session = fixture.history.create();
    await Future.wait([
      _record(session),
      _record(session, id: 'other'),
      _record(session, completed: true),
    ]);
    final page = await session.load(page: 1);
    expect(page.entries.map((e) => e.episodeId), ['ep', 'other']);
    expect(await session.resumePosition('ep'), isNull);
    expect(
      (await session.load(page: 1, watched: true)).entries.singleOrNull?.number,
      '1.5',
    );
  });

  test('deleting progress preserves the other episodes', () async {
    final session = fixture.history.create();
    await _record(session);
    await _record(session, id: 'other');
    await session.remove(['ep']);
    expect((await session.progress('example')).keys, ['other']);
  });

  test('a guest player cannot write into a signed-in session', () async {
    final session = fixture.history.create();
    await fixture.login();
    await expectLater(_record(session), throwsA(isA<HistorySessionExpired>()));
    expect(fixture.requests, isEmpty);
    expect(fixture.guest.value, isNull);
  });

  test(
    'account checkpoints use seconds and stay out of guest storage',
    () async {
      await fixture.login();
      await _record(fixture.history.create());
      expect(fixture.requests.singleOrNull?.data, [
        {'release_episode_id': 'ep', 'time': 12.5, 'is_watched': false},
      ]);
      expect(fixture.guest.value, isNull);
    },
  );

  test('continue watching uses the newest guest entry per release', () async {
    final history = fixture.history.create();
    await _record(history);
    await _record(history, id: 'second');
    expect(
      (await history.continueWatching()).singleOrNull?.episodeId,
      'second',
    );
    await _record(history, id: 'second', completed: true);
    expect(await history.continueWatching(), isEmpty);
  });

  test(
    'account resume suggestions are independent from paged history',
    () async {
      await fixture.login();
      final history = fixture.history.create();
      fixture.response = {
        'data': [
          {
            'id': 42,
            'updated_at': '2026-12-28T10:00:00Z',
            'time': 12.5,
            'is_watched': false,
            'release_episode': {
              'id': 'first',
              'ordinal': 1,
              'duration': 100,
              'release': {
                'alias': 'example',
                'name': {'main': 'Example'},
              },
            },
          },
        ],
      };
      final entry = (await history.continueWatching()).singleOrNull;
      expect(entry?.episodeId, 'first');
      expect(
        entry?.position,
        const Duration(milliseconds: 12500),
      );
      expect(
        fixture.requests.singleOrNull?.path,
        '/accounts/users/me/views/continue',
      );
      expect(fixture.requests.singleOrNull?.queryParameters, {'limit': 8});
      await history.removeEntry(ArgumentError.checkNotNull(entry));
      expect(fixture.requests.lastOrNull?.method, 'DELETE');
      expect(
        fixture.requests.lastOrNull?.path,
        '/accounts/users/me/views/history/42',
      );
      fixture.response = null;
      await expectLater(history.continueWatching(), throwsFormatException);
    },
  );

  test('an absent account timecode does not log the user out', () async {
    await fixture.login();
    fixture.status = 404;
    expect(await fixture.history.create().resumePosition('ep'), isNull);
    expect(fixture.auth.currentToken, isNotNull);
  });

  test('a restricted release does not invalidate authentication', () async {
    await fixture.login();
    fixture.status = 403;
    await expectLater(fixture.library.score(12), throwsA(isA<DioException>()));
    expect(fixture.auth.currentToken, isNotNull);
  });

  test('an expired profile session clears the token', () async {
    await fixture.login();
    fixture.status = 403;
    await expectLater(
      fixture.coreV2.get<Object?>('/accounts/users/me/profile'),
      throwsA(isA<DioException>()),
    );
    expect(fixture.auth.currentToken, isNull);
  });

  test('UTC yesterday excludes the start of today', () {
    final now = DateTime.parse('2026-01-03T02:00:00+05:00');
    expect(
      HistoryPeriod.yesterday.includes(DateTime.utc(2026, 1, 1, 23, 59), now),
      isTrue,
    );
    expect(
      HistoryPeriod.yesterday.includes(DateTime.utc(2026, 1, 2), now),
      isFalse,
    );
  });
}
