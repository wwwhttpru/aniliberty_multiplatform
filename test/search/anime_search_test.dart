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
      const debounce = Duration(milliseconds: 300);
      final repository = _SearchRepository();
      final manager = AnimeSearchSM(repository: repository);
      addTearDown(manager.close);
      final first = manager.search('o', debounce: debounce);
      await tester.pump(const Duration(milliseconds: 180));
      final last = manager.search('one', debounce: debounce);
      await tester.pump(debounce);
      await Future.wait([first, last]);
      expect(repository.queries, ['one']);
    },
  );

  testWidgets(
    'clearing through the widget model cancels a pending response immediately',
    (tester) async {
      final repository = _SearchRepository();
      final manager = AnimeSearchSM(repository: repository);
      addTearDown(manager.close);
      final model = AnimeSearchWM(
        animeSearchSM: manager,
        searchNavigationInteractor: _SearchNavigation(),
        releasesNavigationInteractor: _ReleaseNavigation(),
      )..search('old');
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

class _SearchNavigation extends Fake implements ISearchNavigationInteractor {}

class _ReleaseNavigation extends Fake
    implements IReleasesNavigationInteractor {}

class _SearchRepository implements ISearchRepository {
  final started = Completer<void>();
  final pending = Completer<AnimeSearchModel>();
  final queries = <String>[];

  @override
  Future<AnimeSearchModel> searchReleases(String query) async {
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
