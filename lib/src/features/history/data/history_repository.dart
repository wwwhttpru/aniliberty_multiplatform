import 'dart:async';
import 'dart:convert';

import 'package:aniliberty_multiplatform/src/core/database/database.dart';
import 'package:aniliberty_multiplatform/src/features/auth/data/data.dart';
import 'package:aniliberty_multiplatform/src/features/history/domain/playback_history.dart';
import 'package:collection/collection.dart';
import 'package:dio/dio.dart';

/// Serializes checkpoints across episode transitions and bulk edits.
final class HistoryRepository implements HistoryFactory {
  final IAuthLocalDB _auth;
  final IKeyValueDB<String> _storage;
  final Dio _client;
  Future<void> _pending = Future<void>.value();

  HistoryRepository({
    required this._auth,
    required this._storage,
    required this._client,
  });

  @override
  HistorySession create() =>
      _Session(this, _auth.session, guest: _auth.currentToken == null);

  Future<void> _enqueue(Future<void> Function() action) {
    final result = _pending.then((_) => action());
    // Each caller receives its own error. A failed write must not poison the queue.
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> dispose() => _pending;
}

/// AniLiberty v1 views/history and views/timecodes.
/// https://aniliberty.top/api/docs/v1
final class _Session implements HistorySession {
  static const _views = '/accounts/users/me/views';
  static const _limit = 24;
  final HistoryRepository _repository;
  final Object _session;
  final bool guest;
  const _Session(this._repository, this._session, {required this.guest});

  Dio get _client => _repository._client;
  Options get _options =>
      Options(extra: {AuthInterceptor.sessionKey: _session});

  void _checkSession() {
    if (!identical(_session, _repository._auth.session)) {
      throw const HistorySessionExpired();
    }
  }

  @override
  Future<Duration?> resumePosition(String episodeId) async {
    await _repository._pending;
    _checkSession();
    if (guest) {
      final item = (await _readGuest()).firstWhereOrNull(
        (e) => e.episodeId == episodeId,
      );
      return item == null || item.completed ? null : item.position;
    }
    final response = await _client.get<Object?>(
      '/anime/releases/episodes/${Uri.encodeComponent(episodeId)}/timecode',
      queryParameters: {'_': DateTime.now().microsecondsSinceEpoch},
      options: _options
        ..validateStatus = (status) => status == 200 || status == 404,
    );
    _checkSession();
    if (response.statusCode == 404 || response.data == null) return null;
    final value = _progress(response.data);
    return value.completed ? null : value.position;
  }

  @override
  Future<Set<String>> watchedEpisodeIds() async {
    await _repository._pending;
    _checkSession();
    if (guest) {
      return {
        for (final item in await _readGuest())
          if (item.completed) item.episodeId,
      };
    }

    // The account-wide endpoint returns compact tuples. The per-release
    // endpoint uses objects and cannot be queried once for a whole list.
    final response = await _client.get<Object?>(
      '$_views/timecodes',
      queryParameters: {'_': DateTime.now().microsecondsSinceEpoch},
      options: _options,
    );
    _checkSession();
    final data = response.data;
    if (data is! List<Object?>) {
      throw const FormatException('Invalid timecodes');
    }
    final watched = <String>{};
    for (final row in data) {
      if (row case [final String id, final num seconds, final bool completed]
          when id.isNotEmpty && seconds.isFinite && seconds >= 0) {
        if (completed) {
          watched.add(id);
        } else {
          watched.remove(id);
        }
      } else {
        throw const FormatException('Invalid episode timecode');
      }
    }
    return watched;
  }

  @override
  Future<Map<String, EpisodeProgress>> progress(String alias) async {
    await _repository._pending;
    _checkSession();
    if (guest) {
      return {
        for (final item in await _readGuest())
          if (item.releaseAlias == alias)
            item.episodeId: (
              position: item.position,
              completed: item.completed,
            ),
      };
    }
    final response = await _client.get<Object?>(
      '/anime/releases/${Uri.encodeComponent(alias)}/episodes/timecodes',
      queryParameters: {'_': DateTime.now().microsecondsSinceEpoch},
      options: _options,
    );
    _checkSession();
    if (response.data case final List<Object?> rows) {
      return {for (final row in rows) _episodeId(row): _progress(row)};
    }
    throw const FormatException('Invalid timecodes');
  }

  @override
  Future<List<PlaybackEntry>> continueWatching() async {
    const limit = 8;
    await _repository._pending;
    _checkSession();
    final Iterable<PlaybackEntry> entries;
    if (guest) {
      entries = await _readGuest();
    } else {
      final response = await _client.get<Object?>(
        '$_views/continue',
        options: _options,
        queryParameters: const {'limit': limit},
      );
      _checkSession();
      if (response.data case {'data': final List<Object?> rows}) {
        entries = rows.map(_entry);
      } else {
        throw const FormatException('Invalid continue watching list');
      }
    }
    final seen = <String>{};
    return entries
        .where((entry) => seen.add(entry.releaseAlias) && !entry.completed)
        .take(limit)
        .toList(growable: false);
  }

  @override
  Future<HistoryPage> load({
    required int page,
    HistoryPeriod? period,
    bool? watched,
  }) async {
    await _repository._pending;
    _checkSession();
    if (guest) {
      final now = DateTime.now();
      final entries = await _readGuest();
      final byStatus = entries.where(
        (e) => watched == null || e.completed == watched,
      );
      final byPeriod = entries.where(
        (e) => period == null || period.includes(e.updatedAt, now),
      );
      final result = byPeriod
          .where((e) => watched == null || e.completed == watched)
          .skip((page - 1) * _limit)
          .take(_limit + 1)
          .toList();
      return (
        entries: result.take(_limit).toList(),
        hasNext: result.length > _limit,
        counts: {
          for (final item in HistoryPeriod.values)
            item.name: byStatus
                .where((e) => item.includes(e.updatedAt, now))
                .length,
          'watched': byPeriod.where((e) => e.completed).length,
          'unwatched': byPeriod.where((e) => !e.completed).length,
        },
      );
    }
    final response = await _client.get<Object?>(
      '$_views/history',
      options: _options,
      queryParameters: {
        'page': page,
        'limit': _limit,
        if (period != null) 'f[period]': period.name,
        if (watched != null) 'f[status]': watched ? 'watched' : 'unwatched',
      },
    );
    _checkSession();
    if (response.data case {
      'data': final List<Object?> rows,
      'meta': {'pagination': {'total_pages': final int total}},
    }) {
      final counts = <String, int>{};
      if (response.data case {
        'meta': {'counts': final Map<String, Object?> values},
      }) {
        for (final item in values.entries) {
          if (item.value case final int value when value >= 0) {
            counts[item.key] = value;
          }
        }
      }
      return (
        entries: rows.map(_entry).toList(),
        hasNext: page < total,
        counts: counts,
      );
    }
    throw const FormatException('Invalid history page');
  }

  @override
  Future<void> record({
    required String episodeId,
    required String releaseAlias,
    required String releaseName,
    required double ordinal,
    required Duration position,
    required Duration duration,
    required bool completed,
  }) => save([
    PlaybackEntry(
      episodeId: episodeId,
      releaseAlias: releaseAlias,
      releaseName: releaseName,
      ordinal: ordinal,
      position: position,
      duration: duration,
      completed: completed,
      updatedAt: DateTime.now().toUtc(),
    ),
  ]);

  @override
  Future<void> save(Iterable<PlaybackEntry> entries) {
    final items = List.of(entries);
    return _repository._enqueue(() async {
      _checkSession();
      if (guest) {
        final ids = items.map((e) => e.episodeId).toSet();
        final previous = await _readGuest();
        await _writeGuest([
          ...items,
          ...previous.where((e) => !ids.contains(e.episodeId)),
        ]);
        return;
      }
      for (final batch in items.slices(1000)) {
        await _client.post<void>(
          '$_views/timecodes',
          data: batch.map(_timecode).toList(),
          options: _options,
        );
      }
    });
  }

  @override
  Future<void> removeEntry(PlaybackEntry entry) {
    final id = entry.historyId;
    if (guest || id == null) return remove([entry.episodeId]);
    return _repository._enqueue(() async {
      _checkSession();
      await _client.delete<void>('$_views/history/$id', options: _options);
    });
  }

  @override
  Future<void> remove(Iterable<String> episodeIds) {
    final ids = episodeIds.toSet();
    return _repository._enqueue(() async {
      _checkSession();
      if (guest) {
        final previous = await _readGuest();
        await _writeGuest(previous.where((e) => !ids.contains(e.episodeId)));
        return;
      }
      for (final batch in ids.toList().slices(1000)) {
        await _client.delete<void>(
          '$_views/timecodes',
          data: [
            for (final id in batch) {'release_episode_id': id},
          ],
          options: _options,
        );
      }
    });
  }

  Future<List<PlaybackEntry>> _readGuest() async {
    final raw = await _repository._storage.read();
    _checkSession();
    if (raw == null) return const [];
    final Object? data;
    try {
      data = jsonDecode(raw);
    } on FormatException {
      // A damaged local value should not prevent new checkpoints.
      return const [];
    }
    if (data is! List<Object?>) {
      return const [];
    }
    final items = <PlaybackEntry>[];
    for (final row in data) {
      try {
        items.add(_entry(row));
      } on FormatException {
        // Preserve the remaining valid entries when one row is incomplete.
        continue;
      }
    }
    return items;
  }

  Future<void> _writeGuest(Iterable<PlaybackEntry> items) {
    _checkSession();
    return _repository._storage.createOrUpdate(
      jsonEncode([
        for (final item in items)
          {
            ..._timecode(item),
            'updated_at': item.updatedAt.toIso8601String(),
            'release_episode': {
              'ordinal': item.ordinal,
              'duration': item.duration.inSeconds,
              'release': {
                'alias': item.releaseAlias,
                'name': {'main': item.releaseName},
              },
            },
          },
      ]),
    );
  }
}

Map<String, Object> _timecode(PlaybackEntry e) => {
  'release_episode_id': e.episodeId,
  'time': e.position.inMilliseconds / 1000,
  'is_watched': e.completed,
};

String _episodeId(Object? row) {
  if (row case {'release_episode_id': final String id} when id.isNotEmpty) {
    return id;
  }
  if (row case {'release_episode': {'id': final String id}}
      when id.isNotEmpty) {
    return id;
  }
  throw const FormatException('Missing episode ID');
}

EpisodeProgress _progress(Object? row) {
  if (row case {'time': final num seconds, 'is_watched': final bool watched}
      when seconds >= 0 && (seconds * 1000).isFinite) {
    return (
      position: Duration(milliseconds: (seconds * 1000).round()),
      completed: watched,
    );
  }
  throw const FormatException('Invalid playback progress');
}

PlaybackEntry _entry(Object? row) {
  if (row case {
    'updated_at': final String updated,
    'release_episode': {
      'ordinal': final num ordinal,
      'duration': final int seconds,
      'release': {
        'alias': final String alias,
        'name': {'main': final String title},
      },
    },
  }) {
    final value = _progress(row);
    return PlaybackEntry(
      historyId: switch (row['id']) {
        final int id when id > 0 => id,
        _ => null,
      },
      episodeId: _episodeId(row),
      releaseAlias: alias,
      releaseName: title,
      ordinal: ordinal.toDouble(),
      duration: Duration(seconds: seconds),
      position: value.position,
      completed: value.completed,
      updatedAt: DateTime.parse(updated),
    );
  }
  throw const FormatException('Invalid history entry');
}

/// An operation started under a different user or guest session.
final class HistorySessionExpired implements Exception {
  const HistorySessionExpired();
}
