import 'dart:async';

import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/catalog.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/library_actions.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/library_membership.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/library_screen.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/release_account_actions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_scope/yx_scope.dart';
import 'package:yx_scope_flutter/yx_scope_flutter.dart';

import '../catalog/discovery_host.dart';
import '../catalog/release_fixture.dart';

class _Library extends Fake implements ILibraryRepository {
  final favoriteIds = <int>{};
  final statuses = <int, CollectionStatus>{};
  int? rating = 8;
  int favoriteReads = 0;
  int collectionReads = 0;
  int favoriteWrites = 0;
  int collectionWrites = 0;
  bool failedRead = false;
  bool failedWrite = false;

  @override
  Future<LibraryPage> load(
    LibrarySection section, {
    required int page,
    CollectionStatus? status,
    String search = '',
    LibraryFilters filters = const {},
  }) async {
    final items = <LibraryItem>[
      if (section == LibrarySection.favorites)
        for (final id in favoriteIds)
          if (search.isEmpty || search == 'Release $id')
            LibraryItem(id: id, title: 'Release $id', alias: 'item-$id'),
      for (final entry in statuses.entries)
        if (entry.value == status)
          LibraryItem(
            id: entry.key,
            alias: 'release-${entry.key}',
            title: 'Release ${entry.key}',
            year: 2026,
          ),
    ];
    return (items: items, pages: 1, total: items.length);
  }

  @override
  Future<Set<int>> favorites() async {
    favoriteReads++;
    if (failedRead) throw const FormatException('read failed');
    return Set.of(favoriteIds);
  }

  @override
  Future<Map<int, CollectionStatus>> collections() async {
    collectionReads++;
    return Map.of(statuses);
  }

  @override
  Future<void> setFavorite(int releaseId, {required bool enabled}) async {
    favoriteWrites++;
    if (failedWrite) throw const FormatException('write failed');
    if (enabled) {
      favoriteIds.add(releaseId);
    } else {
      favoriteIds.remove(releaseId);
    }
  }

  @override
  Future<void> setCollection(int releaseId, CollectionStatus? status) async {
    collectionWrites++;
    if (status == null) {
      statuses.remove(releaseId);
    } else {
      statuses[releaseId] = status;
    }
  }

  @override
  Future<int?> score(int releaseId) async => rating;

  @override
  Future<Set<int>> subscriptions() async => {};
}

class _Navigation extends Fake implements IAuthNavigationInteractor {
  int logins = 0;
  @override
  void openLogin() => logins++;
}

class _AuthSM extends Fake implements AuthSM {
  final _states = StreamController<AuthState>.broadcast();
  @override
  AuthState state = const AuthState.authenticated();
  @override
  Stream<AuthState> get stream => _states.stream;

  void update(AuthState next) {
    state = next;
    _states.add(next);
  }

  @override
  Future<void> close() => _states.close();
}

class _Auth extends Fake implements AuthContainerOutputScope {
  @override
  final _AuthSM authSM = _AuthSM();
  @override
  final _Navigation navigationInteractor = _Navigation();
  _Library library = _Library();
  int sessions = 0;

  @override
  ILibraryRepository createLibrary() {
    sessions++;
    return library;
  }
}

class _CatalogRepository extends Fake implements ICatalogRepository {
  @override
  Future<AnimeCatalogReleaseModel> readReleasesFromNetwork({
    required AnimeCatalogQueryModel query,
  }) async => AnimeCatalogReleaseModel(
    data: [discoveryRelease(1)],
    meta: const AnimeCommonMetaModel(
      pagination: AnimeCommonPaginationModel(
        currentPage: 1,
        totalPages: 1,
        perPage: 30,
        total: 1,
        count: 1,
      ),
    ),
  );
}

class _CatalogWM extends Fake implements ICatalogReleaseWM {
  final query = ValueNotifier('');
  final CatalogReleaseSM releases;
  _CatalogWM(this.releases);

  @override
  String get search => query.value;

  @override
  void onSearch(String value) => query.value = value;

  @override
  void openPage(CatalogFilterEntity filter, int page) =>
      unawaited(releases.onRefresh(filter, firstPage: page));

  @override
  void onScrollList() {}
}

class _Catalog extends Fake implements CatalogContainerOutputScope {
  final _repository = _CatalogRepository();

  @override
  final CatalogFilterSM catalogFilterSM = CatalogFilterSM();
  @override
  late final CatalogReleaseSM catalogReleaseSM = CatalogReleaseSM(
    repository: _repository,
  );
  @override
  late final CatalogReferencesSM catalogReferencesSM = CatalogReferencesSM(
    repository: _repository,
  );
  @override
  late final _CatalogWM catalogReleaseWM = _CatalogWM(catalogReleaseSM);

  Future<void> dispose() async {
    catalogReleaseWM.query.dispose();
    await catalogFilterSM.close();
    await catalogReleaseSM.close();
    await catalogReferencesSM.close();
  }
}

/// The catalog has its own navigator inside a tab. Release pages use the root.
Future<ValueNotifier<bool>> _pumpTab(
  WidgetTester tester,
  _Auth auth, {
  bool active = true,
}) async {
  final visible = ValueNotifier(active);
  final catalog = _Catalog();
  addTearDown(visible.dispose);
  addTearDown(catalog.dispose);
  await tester.pumpWidget(
    discoveryHost<AuthContainerOutputScope>(
      auth,
      ScopeProvider<CatalogContainerOutputScope>(
        holder: ScopeStateHolder(ScopeState.available(scope: catalog)),
        child: ValueListenableBuilder(
          valueListenable: visible,
          builder: (_, enabled, child) => Offstage(
            offstage: !enabled,
            child: TickerMode(
              enabled: enabled,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
          child: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => ValueListenableBuilder(
                valueListenable: catalog.catalogReleaseWM.query,
                builder: (_, query, _) => CatalogReleaseScreen(
                  arguments: {'search': query},
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return visible;
}

Future<void> _pump(
  WidgetTester tester,
  _Auth auth, {
  double width = 320,
  double scale = 1,
  int count = 1,
  ScrollController? scroll,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = Size(width, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    discoveryHost<AuthContainerOutputScope>(
      auth,
      LibraryActionsScope(
        child: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 760),
            textScaler: TextScaler.linear(scale),
          ),
          child: ListView.builder(
            controller: scroll,
            itemCount: count,
            itemBuilder: (context, index) => CatalogReleaseListItem(
              animeRelease: discoveryRelease(index + 1),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  late _Auth auth;
  setUp(() {
    auth = _Auth();
    addTearDown(auth.authSM.close);
  });

  testWidgets(
    'personal search synchronizes route arguments in both directions',
    (tester) async {
      final changes = <Map<String, String>>[];
      auth.library.favoriteIds.addAll([1, 2]);
      Future<void> show(Map<String, String> arguments) async {
        await tester.pumpWidget(
          discoveryHost<AuthContainerOutputScope>(
            auth,
            LibraryScreen(
              section: LibrarySection.favorites,
              arguments: arguments,
              onArgumentsChanged: changes.add,
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show(const {'search': 'Release 2'});
      expect(find.text('Release 1'), findsNothing);
      await tester.enterText(find.byType(TextFormField), 'Release 1');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(changes.singleOrNull, {'search': 'Release 1'});
      await show(const {});
      expect(find.text('Release 1'), findsOneWidget);
      expect(find.text('Release 2'), findsOneWidget);
      expect(changes, hasLength(1));
      await tester.tap(find.byTooltip('Обновить'));
      await tester.pumpAndSettle();
      expect(auth.library.collectionReads, 2);
    },
  );

  testWidgets('favorites use a single membership lookup across view modes', (
    tester,
  ) async {
    auth.library.favoriteIds.addAll([1, 2]);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 720);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      discoveryHost<AuthContainerOutputScope>(
        auth,
        const LibraryScreen(section: LibrarySection.favorites),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Release 1'), findsOneWidget);
    expect(auth.library.favoriteReads, 0);
    await tester.tap(find.byTooltip('Только постеры'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Release 1'), findsOneWidget);
    await tester.tap(find.byTooltip('Добавить в коллекцию').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Смотрю'));
    await tester.pumpAndSettle();
    expect(auth.library.statuses, {1: CollectionStatus.watching});
    expect(auth.library.collectionReads, 1);
    await tester.tap(find.byTooltip('Показать описание'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Коллекция: Смотрю'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'missing');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сбросить всё'));
    await tester.pumpAndSettle();
    expect(find.text('Release 2'), findsOneWidget);
    expect(auth.library.collectionReads, 1);
  });

  testWidgets(
    'a collection row can move and remove without opening a release',
    (tester) async {
      auth.library.statuses[5] = CollectionStatus.planned;
      await tester.pumpWidget(
        discoveryHost<AuthContainerOutputScope>(
          auth,
          const LibraryScreen(section: LibrarySection.collections),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder finder) async {
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(find.byTooltip('Добавить в избранное'));
      expect(auth.library.favoriteIds, {5});
      expect(auth.library.collectionReads, 0);
      await tap(find.byTooltip('Действия с релизом'));
      expect(find.text('В «Запланировано»'), findsNothing);
      await tap(find.text('В «Смотрю»'));
      expect(auth.library.statuses[5], CollectionStatus.watching);
      expect(find.text('Release 5'), findsNothing);
      await tap(find.text('Смотрю'));
      expect(find.text('Release 5'), findsOneWidget);
      await tap(find.byTooltip('Действия с релизом'));
      await tap(find.text('Убрать из списка'));
      expect(auth.library.statuses, isEmpty);
      expect(auth.library.collectionWrites, 2);
      expect(find.text('В списке нет релизов'), findsOneWidget);
    },
  );

  for (final width in [320.0, 480.0, 1024.0]) {
    testWidgets('guest catalog actions open login at $width px and 2x text', (
      tester,
    ) async {
      auth.authSM.state = const AuthState.unauthenticated();
      await _pump(tester, auth, width: width, scale: 2);
      await tester.tap(find.byTooltip('Добавить в избранное'));
      await tester.tap(find.byTooltip('Добавить в коллекцию'));
      expect(auth.navigationInteractor.logins, 2);
      expect(auth.sessions, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('scroll and remount use the same lists and retain mutations', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await _pump(tester, auth, count: 100, scroll: scroll);
    await tester.tap(find.byTooltip('Добавить в избранное').first);
    await tester.pumpAndSettle();
    expect(auth.library.favoriteIds, {1});
    scroll.jumpTo(4500);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Убрать из избранного'), findsNothing);
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Убрать из избранного'), findsOneWidget);
    expect(auth.sessions, 1);
    expect(auth.library.favoriteReads, 1);
    expect(auth.library.collectionReads, 1);
    await tester.tap(find.byTooltip('Убрать из избранного'));
    await tester.pumpAndSettle();
    expect(auth.library.favoriteIds, isEmpty);
    expect(auth.library.favoriteWrites, 2);
  });

  testWidgets('collection chooser supports add, change, cancel and remove', (
    tester,
  ) async {
    await _pump(tester, auth, width: 1024);
    await tester.tap(find.text('В коллекцию'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Смотрю'));
    await tester.pumpAndSettle();
    expect(auth.library.statuses[1], CollectionStatus.watching);
    await tester.tap(find.text('Смотрю'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Запланировано'));
    await tester.pumpAndSettle();
    expect(auth.library.statuses[1], CollectionStatus.planned);
    await tester.tap(find.text('Запланировано'));
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(auth.library.collectionWrites, 2);
    await tester.tap(find.text('Запланировано'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Убрать из коллекции'));
    await tester.pumpAndSettle();
    expect(auth.library.statuses, isEmpty);
    expect(auth.library.collectionWrites, 3);
    expect(auth.library.favoriteReads, 1);
    expect(auth.library.collectionReads, 1);
  });

  testWidgets('a root detail route refreshes a nested catalog only on return', (
    tester,
  ) async {
    await _pumpTab(tester, auth);
    final root = Navigator.of(
      tester.element(find.byType(CatalogReleaseScreen)),
      rootNavigator: true,
    );
    final route = root.push<void>(
      MaterialPageRoute(builder: (_) => const Scaffold()),
    );
    await tester.pumpAndSettle();
    auth.library.favoriteIds.add(1);
    auth.library.statuses[1] = CollectionStatus.postponed;
    root.pop();
    await tester.pumpAndSettle();
    await route;
    expect(find.text('В избранном'), findsOneWidget);
    expect(find.text('Отложено'), findsOneWidget);
    expect(auth.library.favoriteReads, 2);
    expect(auth.library.collectionReads, 2);
    await tester.tap(find.text('В избранном'));
    await tester.pumpAndSettle();
    expect(auth.library.favoriteIds, isEmpty);
  });

  testWidgets(
    'reactivating the catalog tab refreshes once but edits reuse the cache',
    (tester) async {
      final active = await _pumpTab(tester, auth, active: false);
      expect(auth.library.favoriteReads, 0);
      active.value = true;
      await tester.pumpAndSettle();
      for (final query in ['a', 'an', 'ani']) {
        await tester.enterText(find.byType(TextField), query);
        await tester.pumpAndSettle();
      }
      expect(auth.library.favoriteReads, 1);
      expect(auth.library.collectionReads, 1);
      active.value = false;
      await tester.pumpAndSettle();
      auth.library.favoriteIds.add(1);
      active.value = true;
      await tester.pumpAndSettle();
      expect(find.text('В избранном'), findsOneWidget);
      expect(auth.library.favoriteReads, 2);
      expect(auth.library.collectionReads, 2);
      expect(auth.sessions, 1);
    },
  );

  testWidgets('guest in a nested catalog can sign in without a list request', (
    tester,
  ) async {
    auth.authSM.state = const AuthState.unauthenticated();
    await _pumpTab(tester, auth);
    await tester.tap(find.text('В коллекцию'));
    expect(auth.navigationInteractor.logins, 1);
    expect(auth.sessions, 0);
    auth.library.statuses[1] = CollectionStatus.watching;
    auth.authSM.update(const AuthState.authenticated());
    await tester.pumpAndSettle();
    expect(find.text('Смотрю'), findsOneWidget);
    expect(auth.library.collectionReads, 1);
  });

  testWidgets('returning from details refreshes both endpoints once', (
    tester,
  ) async {
    await _pump(tester, auth, count: 20);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    final route = navigator.push<void>(
      MaterialPageRoute(builder: (_) => const Scaffold()),
    );
    await tester.pumpAndSettle();
    auth.library.favoriteIds.add(1);
    auth.library.statuses[2] = CollectionStatus.postponed;
    navigator.pop();
    await tester.pumpAndSettle();
    await route;
    expect(find.byTooltip('Убрать из избранного'), findsOneWidget);
    expect(find.byTooltip('Коллекция: Отложено'), findsOneWidget);
    expect(auth.library.favoriteReads, 2);
    expect(auth.library.collectionReads, 2);
  });

  testWidgets('authentication change keeps scroll and drops old account data', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    auth.library.favoriteIds.addAll(List.generate(30, (i) => i + 1));
    await _pump(tester, auth, count: 30, scroll: scroll);
    scroll.jumpTo(1000);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Убрать из избранного'), findsWidgets);
    auth.authSM.update(const AuthState.unauthenticated());
    await tester.pumpAndSettle();
    expect(scroll.offset, 1000);
    expect(find.byTooltip('Убрать из избранного'), findsNothing);
    auth.library = _Library();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    final route = navigator.push<void>(
      MaterialPageRoute(builder: (_) => const Scaffold()),
    );
    await tester.pumpAndSettle();
    auth.authSM.update(const AuthState.authenticated());
    await tester.pumpAndSettle();
    expect(auth.library.favoriteReads, 0);
    navigator.pop();
    await tester.pumpAndSettle();
    await route;
    expect(scroll.offset, 1000);
    expect(auth.library.favoriteReads, 1);
    expect(auth.library.collectionReads, 1);
    expect(find.byTooltip('Убрать из избранного'), findsNothing);
    expect(auth.sessions, 2);
  });

  testWidgets('a pending dialog cannot write to a different account', (
    tester,
  ) async {
    await _pump(tester, auth);
    final old = auth.library;
    await tester.tap(find.byTooltip('Добавить в коллекцию'));
    await tester.pumpAndSettle();
    auth.authSM.update(const AuthState.unauthenticated());
    await tester.pumpAndSettle();
    auth.library = _Library();
    auth.authSM.update(const AuthState.authenticated());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Запланировано'));
    await tester.pumpAndSettle();
    expect(old.collectionWrites, 0);
    expect(auth.library.collectionWrites, 0);
    expect(auth.library.collectionReads, 1);
    expect(find.byTooltip('Добавить в коллекцию'), findsOneWidget);
  });

  testWidgets(
    'retry is scoped to one endpoint and failed writes retain membership',
    (tester) async {
      auth.library
        ..failedRead = true
        ..statuses[1] = CollectionStatus.watching;
      await _pump(tester, auth);
      expect(find.byTooltip('Коллекция: Смотрю'), findsOneWidget);
      auth.library.failedRead = false;
      await tester.tap(find.byTooltip('Повторить загрузку: Избранное'));
      await tester.pumpAndSettle();
      expect(auth.library.favoriteReads, 2);
      expect(auth.library.collectionReads, 1);
      auth.library.failedWrite = true;
      await tester.tap(find.byTooltip('Добавить в избранное'));
      await tester.pumpAndSettle();
      expect(find.text('Не удалось сохранить изменение'), findsOneWidget);
      expect(find.byTooltip('Добавить в избранное'), findsOneWidget);
    },
  );

  testWidgets(
    'a release refreshes membership and rating after visiting a personal list',
    (tester) async {
      auth.library.statuses[1] = CollectionStatus.planned;
      await tester.pumpWidget(
        discoveryHost<AuthContainerOutputScope>(
          auth,
          ReleaseAccountActions(release: discoveryRelease(1)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Запланировано'), findsOneWidget);
      expect(find.text('Моя оценка: 8'), findsOneWidget);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(
        navigator.push<void>(
          MaterialPageRoute(
            builder: (_) => const Scaffold(body: Text('Personal list')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      auth.library.statuses.clear();
      auth.library.favoriteIds.add(1);
      auth.library.rating = null;
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.text('В коллекцию'), findsOneWidget);
      expect(find.text('В избранном'), findsOneWidget);
      expect(find.text('Оценить'), findsOneWidget);
      expect(auth.library.collectionReads, 2);
      expect(auth.library.favoriteReads, 2);
    },
  );

  testWidgets('detail actions still show ratings and subscriptions', (
    tester,
  ) async {
    await tester.pumpWidget(
      discoveryHost<AuthContainerOutputScope>(
        auth,
        ReleaseAccountActions(release: discoveryRelease(1)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Моя оценка: 8'), findsOneWidget);
    expect(find.text('Подписаться'), findsOneWidget);
    await tester.tap(find.text('В избранное'));
    await tester.pumpAndSettle();
    expect(find.text('В избранном'), findsOneWidget);
    expect(auth.library.favoriteIds, {1});
    expect(auth.library.favoriteReads, 1);
    expect(auth.library.collectionReads, 1);
  });

  test(
    'pending mutation is deduplicated and refresh waits for completion',
    () async {
      final ready = Completer<void>();
      final items = <int, bool>{};
      var writes = 0;
      var reads = 0;
      final source = LibraryMembership<bool>(
        read: () async {
          reads++;
          return Map.of(items);
        },
        write: (id, value) async {
          writes++;
          await ready.future;
          items[id] = value ?? false;
        },
      );
      addTearDown(source.dispose);
      await source.refresh();
      final pending = source.set(1, true);
      await source.set(1, true);
      await source.refresh();
      expect(reads, 1);
      expect(writes, 1);
      ready.complete();
      await pending;
      expect(reads, 2);
      expect(source.value(1), isTrue);
    },
  );
}
