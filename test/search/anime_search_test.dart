import 'dart:async';

import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:aniliberty_multiplatform/src/features/search/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/search/widget/widget_model/search_wm.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('clearing the query supersedes an unfinished request', () async {
    final repository = _SearchRepository();
    final manager = AnimeSearchSM(repository: repository);
    addTearDown(manager.close);
    final oldRequest = manager.search('old');
    await repository.started.future;
    await manager.search('');
    repository.pending.complete(const AnimeSearchModel(releases: []));
    await oldRequest;
    expect(manager.state, const AnimeSearchState.idle());
  });

  test(
    'network failure remains distinct from an empty search result',
    () async {
      final manager = AnimeSearchSM(repository: _SearchRepository());
      addTearDown(manager.close);
      await manager.search('offline');
      expect(manager.state, const AnimeSearchState.error());
      await manager.search('missing');
      expect(
        manager.state,
        const AnimeSearchState.success(
          animeSearch: AnimeSearchModel(releases: []),
        ),
      );
    },
  );

  testWidgets(
    'typing before the debounce expires requests only the latest title',
    (tester) async {
      final repository = _SearchRepository();
      final manager = AnimeSearchSM(repository: repository);
      addTearDown(manager.close);
      final model = _model(manager)..search('o');
      addTearDown(model.dispose);
      await tester.pump(const Duration(milliseconds: 180));
      model.search('one');
      await tester.pump(const Duration(milliseconds: 299));
      expect(repository.queries, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(repository.queries, ['one']);
    },
  );

  testWidgets('retry does not wait or leave a second request scheduled', (
    tester,
  ) async {
    final repository = _SearchRepository();
    final manager = AnimeSearchSM(repository: repository);
    addTearDown(manager.close);
    final model = _model(manager)
      ..search('title')
      ..retry();
    addTearDown(model.dispose);
    await tester.pump();
    expect(repository.queries, ['title']);
    await tester.pump(const Duration(milliseconds: 300));
    expect(repository.queries, ['title']);
  });

  testWidgets('disposing the widget model stops the input timer', (
    tester,
  ) async {
    final repository = _SearchRepository();
    final manager = AnimeSearchSM(repository: repository);
    addTearDown(manager.close);
    final model = _model(manager)..search('title');
    await model.dispose();
    await tester.pump(const Duration(milliseconds: 300));
    expect(repository.queries, isEmpty);
  });

  testWidgets('a late error cannot replace results or notify the observer', (
    tester,
  ) async {
    final repository = _SearchRepository();
    final manager = _ObservedSearch(repository: repository);
    addTearDown(manager.close);
    final first = manager.search('old');
    await repository.started.future;
    await manager.search('next');
    repository.pending.completeError(Exception('late error'));
    await first;
    await tester.pump();
    expect(manager.state.isSuccess, isTrue);
    expect(manager.errors, isEmpty);
  });

  testWidgets(
    'clearing through the widget model cancels a pending response immediately',
    (tester) async {
      final repository = _SearchRepository();
      final manager = AnimeSearchSM(repository: repository);
      addTearDown(manager.close);
      final model = _model(manager)..search('old');
      addTearDown(model.dispose);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(repository.started.isCompleted, isTrue);
      model.search(' ');
      await tester.pump();
      repository.pending.complete(const AnimeSearchModel(releases: []));
      await tester.pump();
      expect(manager.state, const AnimeSearchState.idle());
    },
  );

  test('a missing response body does not block the next query', () async {
    final manager = AnimeSearchSM(repository: _SearchRepository());
    addTearDown(manager.close);
    await manager.search('invalid');
    expect(manager.state, const AnimeSearchState.error());
    await manager.search('valid');
    expect(
      manager.state,
      const AnimeSearchState.success(
        animeSearch: AnimeSearchModel(releases: []),
      ),
    );
  });
}

AnimeSearchWM _model(AnimeSearchSM manager) => AnimeSearchWM(
  animeSearchSM: manager,
  searchNavigationInteractor: _SearchNavigation(),
  releasesNavigationInteractor: _ReleaseNavigation(),
);

class _ObservedSearch extends AnimeSearchSM {
  final errors = <Object>[];
  _ObservedSearch({required super.repository});

  @override
  void onError(Object error, StackTrace stackTrace, Object? identifier) {
    errors.add(error);
    super.onError(error, stackTrace, identifier);
  }
}

class _SearchNavigation extends Fake implements ISearchNavigationInteractor {}

class _ReleaseNavigation extends Fake
    implements IReleasesNavigationInteractor {}

class _SearchRepository implements ISearchRepository {
  final started = Completer<void>();
  final pending = Completer<AnimeSearchModel>();
  final queries = <String>[];

  @override
  Future<AnimeSearchModel> searchReleases(
    String query, {
    required SearchCancellation cancellation,
  }) async {
    queries.add(query);
    if (query == 'invalid') throw ArgumentError.notNull('response');
    if (query == 'offline') throw Exception('offline');
    if (query == 'old') {
      started.complete();
      return pending.future;
    }
    return const AnimeSearchModel(releases: []);
  }
}
