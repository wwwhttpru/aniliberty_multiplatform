import 'dart:async';

import 'package:aniliberty_multiplatform/src/core/adaptive/adaptive_scope.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/search/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/search/widget/local_search_field.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

  for (final size in [const Size(320, 640), const Size(1280, 720)]) {
    testWidgets('local search clears by button at $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final queries = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: AdaptiveScope(
            child: Scaffold(
              body: LocalSearchField(hint: 'Поиск', onChanged: queries.add),
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'Драма');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Очистить поиск'));
      await tester.pumpAndSettle();
      expect(queries, ['Драма', '']);
      expect(find.text('Драма'), findsNothing);
    });
  }
}

class _SearchRepository implements ISearchRepository {
  final started = Completer<void>();
  final pending = Completer<AnimeSearchModel>();
  final queries = <String>[];

  @override
  Future<AnimeSearchModel> searchReleases(String query) async {
    queries.add(query);
    if (query == 'offline') throw Exception('offline');
    if (query == 'old') {
      started.complete();
      return pending.future;
    }
    return const AnimeSearchModel(releases: []);
  }
}
