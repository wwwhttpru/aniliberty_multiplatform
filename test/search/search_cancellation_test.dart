import 'dart:async';
import 'dart:typed_data';

import 'package:aniliberty_multiplatform/src/core/network/app_network.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:aniliberty_multiplatform/src/features/search/data/data.dart';
import 'package:aniliberty_multiplatform/src/features/search/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/search/widget/widget_model/search_wm.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final next in ['new', '', null]) {
    final action = switch (next) {
      null => 'disposal',
      '' => 'clearing',
      _ => 'new input',
    };
    test('$action cancels the HTTP request before its replacement', () async {
      final adapter = _Adapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'))
        ..httpClientAdapter = adapter;
      addTearDown(() => dio.close(force: true));
      final manager = AnimeSearchSM(
        repository: SearchRepository(
          remoteDB: SearchRemoteDB(appNetwork: _Network(dio)),
        ),
      );
      addTearDown(manager.close);
      final model =
          AnimeSearchWM(
              animeSearchSM: manager,
              searchNavigationInteractor: _SearchNavigation(),
              releasesNavigationInteractor: _ReleaseNavigation(),
            )
            ..search('old')
            ..retry();
      await adapter.started.future;
      final hasNext = next != null && next.isNotEmpty;
      final settled = manager.stream.firstWhere(
        (state) => hasNext ? state.isSuccess : state.isIdle,
      );
      if (next == null) {
        await model.dispose();
      } else {
        addTearDown(model.dispose);
        model.search(next);
      }
      await adapter.cancelled.future;
      expect(adapter.queries, ['old']);
      expect(manager.state.isError, isFalse);
      await settled;
      expect(adapter.queries, ['old', if (hasNext) next]);
    });
  }

  test('closing the manager cancels a running operation', () async {
    final remote = _DelayedRemote();
    final manager = AnimeSearchSM(
      repository: SearchRepository(remoteDB: remote),
    );
    final request = manager.search('old');
    final cancellation = await remote.started.future;
    await manager.close();
    expect(cancellation.isCancelled, isTrue);
    remote.response.complete(const AnimeSearchModel(releases: []));
    await request;
  });

  test('a cancelled response never enters the cache', () async {
    final remote = _DelayedRemote();
    final repository = SearchRepository(remoteDB: remote);
    final first = SearchCancellation();
    final result = repository.searchReleases('old', cancellation: first);
    await remote.started.future;
    first.cancel();
    remote.response.complete(const AnimeSearchModel(releases: []));
    await result;
    await repository.searchReleases('old', cancellation: SearchCancellation());
    expect(remote.calls, 2);
    await repository.searchReleases('old', cancellation: SearchCancellation());
    expect(remote.calls, 2);
  });
}

class _DelayedRemote implements ISearchRemoteDB {
  final started = Completer<SearchCancellation>();
  final response = Completer<AnimeSearchModel>();
  int calls = 0;

  @override
  Future<AnimeSearchModel> searchReleases(
    String query, {
    required SearchCancellation cancellation,
  }) {
    calls++;
    if (!started.isCompleted) started.complete(cancellation);
    return response.future;
  }
}

class _Network implements AppNetwork {
  @override
  final Dio coreV2;
  _Network(this.coreV2);
}

class _Adapter implements HttpClientAdapter {
  final queries = <Object?>[];
  final started = Completer<void>();
  final cancelled = Completer<void>();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final query = options.queryParameters['query'];
    queries.add(query);
    if (query == 'old') {
      if (cancelFuture == null) fail('No cancellation signal at the adapter');
      started.complete();
      await cancelFuture;
      cancelled.complete();
      throw DioException.requestCancelled(
        requestOptions: options,
        reason: 'cancelled',
      );
    }
    return ResponseBody.fromString(
      '[]',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _SearchNavigation extends Fake implements ISearchNavigationInteractor {}

class _ReleaseNavigation extends Fake
    implements IReleasesNavigationInteractor {}
