import 'package:aniliberty_multiplatform/src/features/auth/data/data.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library.dart';
import 'package:collection/collection.dart';
import 'package:dio/dio.dart';

/// Accounts.Users.Me and Anime.Releases.Rating in https://aniliberty.top/api/docs/v1
final class LibraryRepository implements ILibraryRepository {
  static const _me = '/accounts/users/me';
  static const _notifications = '$_me/settings/notifications';
  final Dio _client;
  final Object _session;
  const LibraryRepository({required this._client, required this._session});

  Future<Object?> _request(
    String path, {
    String method = 'GET',
    Object? body,
    Map<String, Object>? query,
  }) async {
    try {
      final result = await _client.request<Object?>(
        path,
        data: body,
        queryParameters: query,
        options: Options(
          method: method,
          extra: {AuthInterceptor.sessionKey: _session},
        ),
      );
      return result.data;
    } on DioException catch (error, stack) {
      final restricted = path.startsWith(_notifications) && method != 'GET';
      if (restricted && error.response?.statusCode == 403) {
        Error.throwWithStackTrace(NotificationOriginRequired(error), stack);
      }
      rethrow;
    }
  }

  @override
  Future<LibraryPage> load(
    LibrarySection section, {
    required int page,
    CollectionStatus? status,
    String search = '',
    LibraryFilters filters = const {},
  }) async {
    final path = switch (section) {
      LibrarySection.favorites => '$_me/favorites/releases',
      LibrarySection.collections => '$_me/collections/releases',
      LibrarySection.notifications => '$_notifications/releases',
    };
    final data = await _request(
      path,
      query: {
        'page': page,
        'limit': 20,
        if (status != null) 'type_of_collection': status.name.toUpperCase(),
        if (search.trim().isNotEmpty) 'f[search]': search.trim(),
        for (final entry in filters.entries)
          if (entry.value.isNotEmpty)
            'f[${_filterKey(entry.key)}]': entry.value.join(','),
      },
    );
    if (data case {
      'data': final List<Object?> items,
      'meta': {
        'pagination': {
          'total_pages': final int pages,
          'total': final int total,
        },
      },
    }) {
      return (items: items.map(_item).toList(), pages: pages, total: total);
    }
    throw const FormatException('Invalid library page');
  }

  @override
  Future<FilterOptions> options(LibrarySection section) async {
    if (section == LibrarySection.notifications) return const {};
    final result = <LibraryFilter, Map<String, String>>{};
    final keys = LibraryFilter.values.where(
      (key) =>
          key != LibraryFilter.sorting || section == LibrarySection.favorites,
    );
    await Future.wait(
      keys.map((key) async {
        final name = _filterKey(key).replaceAll('_', '-');
        final values = await _request('$_me/${section.name}/references/$name');
        if (values is! List<Object?>) {
          throw const FormatException('Invalid library filters');
        }
        result[key] = Map.fromEntries(values.map(_option));
      }),
    );
    return result;
  }

  @override
  Future<Set<int>> favorites() => _ids('$_me/favorites/ids');

  @override
  Future<Set<int>> subscriptions() => _ids('$_notifications/releases/ids');

  Future<Set<int>> _ids(String path) async {
    final ids = await _request(path);
    if (ids is List<Object?> && ids.every((id) => id is int)) {
      return ids.whereType<int>().toSet();
    }
    throw const FormatException('Invalid release IDs');
  }

  @override
  Future<Map<int, CollectionStatus>> collections() async {
    final rows = await _request('$_me/collections/ids');
    if (rows is! List<Object?>) {
      throw const FormatException('Invalid collection');
    }
    final result = <int, CollectionStatus>{};
    for (final row in rows) {
      if (row case [final int id, final String value]) {
        result[id] = _status(value);
      } else {
        throw const FormatException('Invalid collection item');
      }
    }
    return result;
  }

  @override
  Future<int?> score(int releaseId) async {
    final data = await _request(
      '/anime/releases/$releaseId/rating',
      query: {'_': DateTime.now().microsecondsSinceEpoch},
    );
    return _score(data, releaseId);
  }

  int? _score(Object? data, int releaseId) {
    if (data case {'release_id': final num id} when id != releaseId) {
      throw const FormatException('Unexpected release in rating');
    }
    if (data case {'score': final int? value}) return value;
    throw const FormatException('Invalid score');
  }

  @override
  Future<void> setScore(int releaseId, int? score) async {
    if (score != null) RangeError.checkValueInInterval(score, 1, 10);
    final response = await _request(
      '/anime/releases/$releaseId/rating',
      method: score == null ? 'DELETE' : 'POST',
      body: score == null ? null : {'score': score},
    );
    if (_score(response, releaseId) != score) {
      throw const FormatException(
        'Server did not confirm the requested rating',
      );
    }
  }

  @override
  Future<void> setFavorite(int releaseId, {required bool enabled}) async {
    await _request(
      '$_me/favorites',
      method: enabled ? 'POST' : 'DELETE',
      body: [
        {'release_id': releaseId},
      ],
    );
  }

  @override
  Future<void> setCollection(int releaseId, CollectionStatus? status) async {
    await _request(
      '$_me/collections',
      method: status == null ? 'DELETE' : 'POST',
      body: [
        {
          'release_id': releaseId,
          if (status != null) 'type_of_collection': status.name.toUpperCase(),
        },
      ],
    );
  }

  @override
  Future<void> setSubscription(int releaseId, {required bool enabled}) async {
    await _request(
      '$_notifications/releases/$releaseId',
      method: enabled ? 'PUT' : 'DELETE',
    );
  }

  @override
  Future<List<PushDevice>> devices() async {
    final data = await _request('$_notifications/subscriptions');
    if (data is! List<Object?>) throw const FormatException('Invalid devices');
    return data.map(_device).toList(growable: false);
  }

  @override
  Future<NotificationSettings> notifications() async =>
      _settings(await _request(_notifications));

  @override
  Future<NotificationSettings> changeNotifications({
    required bool enabled,
    CollectionStatus? collection,
    bool favorites = false,
  }) async {
    final type = switch ((collection, favorites)) {
      (null, false) => 'ALL',
      (null, true) => 'FAVORITES',
      (CollectionStatus(), false) => 'COLLECTION',
      (CollectionStatus(), true) => throw ArgumentError(
        'Ambiguous notification target',
      ),
    };
    return _settings(
      await _request(
        _notifications,
        method: 'PATCH',
        body: {
          'type': type,
          'is_enabled': enabled,
          if (collection != null) 'target': collection.name.toUpperCase(),
        },
      ),
    );
  }
}

String _filterKey(LibraryFilter filter) => switch (filter) {
  LibraryFilter.ageRatings => 'age_ratings',
  LibraryFilter.genres ||
  LibraryFilter.types ||
  LibraryFilter.sorting ||
  LibraryFilter.years => filter.name,
};

CollectionStatus _status(Object? value) {
  final status = CollectionStatus.values.firstWhereOrNull(
    (item) => item.name.toUpperCase() == value,
  );
  if (status == null) throw const FormatException('Unknown collection');
  return status;
}

PushDevice _device(Object? data) {
  if (data case {
    'is_standalone': final bool standalone,
    'is_active': final bool active,
    'created_at': final String created,
    'browser': final String? browser,
    'platform': final String? platform,
  }) {
    return (
      standalone: standalone,
      active: active,
      createdAt: DateTime.parse(created),
      browser: browser,
      platform: platform,
    );
  }
  throw const FormatException('Invalid notification device');
}

NotificationSettings _settings(Object? data) {
  if (data case {
    'is_available': final bool available,
    'all': final bool all,
    'favorites': final bool favorites,
    'collections': final List<Object?> types,
  }) {
    return (
      available: available,
      all: all,
      favorites: favorites,
      collections: types.map(_status).toSet(),
    );
  }
  throw const FormatException('Invalid notification settings');
}

MapEntry<String, String> _option(Object? row) => switch (row) {
  final int year => MapEntry('$year', '$year'),
  {'id': final int id, 'name': final String name} => MapEntry('$id', name),
  {'value': final String key, 'label': final String label} => MapEntry(
    key,
    label,
  ),
  {'value': final String key, 'description': final String label} => MapEntry(
    key,
    label,
  ),
  _ => throw const FormatException('Invalid filter option'),
};

LibraryItem _item(Object? row) {
  if (row case {'release_id': final int id, 'release': null}) {
    return LibraryItem(id: id, title: 'Релиз недоступен');
  }
  if (row case {'release': final Object release}) return _item(release);
  if (row case {
    'id': final int id,
    'alias': final String alias,
    'name': {'main': final String name},
  }) {
    final episodes = <LibraryEpisode>[
      if (row['episodes'] case final List<Object?> items)
        for (final item in items)
          if (item
              case {
                'id': final String episodeId,
                'ordinal': final num ordinal,
                'duration': final int seconds,
              }
              when episodeId.isNotEmpty && seconds >= 0)
            (
              id: episodeId,
              ordinal: ordinal.toDouble(),
              duration: Duration(seconds: seconds),
            ),
    ]..sort((a, b) => a.ordinal.compareTo(b.ordinal));
    return LibraryItem(
      id: id,
      alias: alias,
      title: name,
      year: switch (row['year']) {
        final int year => year,
        _ => null,
      },
      poster: switch (row['poster']) {
        {'preview': final String path} => path,
        _ => null,
      },
      format: switch (row['type']) {
        {'description': final String type} => type,
        _ => null,
      },
      ageRating: switch (row['age_rating']) {
        {'label': final String age} => age,
        _ => null,
      },
      genres: [
        if (row['genres'] case final List<Object?> genres)
          for (final genre in genres)
            if (genre case {'name': final String name}) name,
      ],
      episodes: episodes,
      episodesTotal: switch (row['episodes_total']) {
        final int total => total,
        _ => null,
      },
      isOngoing: row['is_ongoing'] == true,
    );
  }
  throw const FormatException('Invalid library item');
}
