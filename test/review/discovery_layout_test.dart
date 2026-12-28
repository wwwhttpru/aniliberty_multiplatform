import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/app/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/widget/catalog_release/catalog_release_list_item.dart';
import 'package:aniliberty_multiplatform/src/features/feed/feed.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/franchises.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_scope/yx_scope.dart';
import 'package:yx_scope_flutter/yx_scope_flutter.dart';

import '../catalog/release_fixture.dart';

void main() {
  for (final scale in [1.0, 1.5, 2.0]) {
    testWidgets('feed retry stays visible at text scale $scale', (
      tester,
    ) async {
      var called = false;
      await _pumpLayout(
        tester,
        FeedCategoryItem(
          title: 'Расписание',
          subtitle: 'Сегодня',
          onTap: () {},
          child: ErrorLayout(onTap: () => called = true),
        ),
        scale: scale,
      );
      await tester.tap(find.text('Обновить'));
      expect(called, isTrue);
    });
  }

  testWidgets('retry works in a non-scrollable sliver child', (tester) async {
    var called = false;
    await _pumpLayout(
      tester,
      CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: ErrorLayout(onTap: () => called = true),
          ),
        ],
      ),
    );
    await tester.tap(find.text('Обновить'));
    expect(called, isTrue);
  });

  for (final width in [320.0, 1024.0]) {
    testWidgets('catalog text can grow at width $width', (tester) async {
      const title = 'История о путешествии над тёмным лесом';
      final release = discoveryRelease(
        1,
        name: const AnimeReleaseNameModel(main: title, english: 'Forest'),
      ).copyWith(description: 'A journey through the forest');
      await _pumpLayout(
        tester,
        ListView(children: [CatalogReleaseListItem(animeRelease: release)]),
        width: width,
      );
      expect(find.text(title), findsOneWidget);
      expect(find.text('Forest'), findsOneWidget);
      expect(
        tester.getBottomLeft(find.text('A journey through the forest')).dy,
        lessThanOrEqualTo(tester.getBottomLeft(find.byType(Card)).dy),
      );
    });
  }

  for (final state in [
    const FranchiseState.error(),
    const FranchiseState.progress(),
  ]) {
    testWidgets('franchise can be closed from $state', (tester) async {
      final scope = await _pumpFranchise(tester, state);
      expect(scope.franchiseWM.readCount, 1);
      if (state.isError) {
        await tester.tap(find.text('Обновить'));
        expect(scope.franchiseWM.readCount, 2);
      }
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('List'), findsOneWidget);
    });
  }

  testWidgets('empty franchise shows an explicit message', (tester) async {
    await _pumpFranchise(tester, _franchise(const []));
    expect(find.text('Нет доступных релизов'), findsOneWidget);
  });

  testWidgets('franchise follows API watch order instead of array order', (
    tester,
  ) async {
    await _pumpFranchise(tester, _franchise([_part(2), _part(1)]));
    expect(
      tester.getTopLeft(find.text('#1')).dy,
      lessThan(tester.getTopLeft(find.text('#2')).dy),
    );
  });
}

Future<void> _pumpLayout(
  WidgetTester tester,
  Widget child, {
  double width = 320,
  double scale = 2,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 800);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    _appScope(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 800),
            textScaler: TextScaler.linear(scale),
          ),
          child: AdaptiveScope(child: Scaffold(body: child)),
        ),
      ),
    ),
  );
}

Future<_FranchiseScope> _pumpFranchise(
  WidgetTester tester,
  FranchiseState state,
) async {
  final scope = _FranchiseScope(state);
  await tester.pumpWidget(
    _appScope(
      ScopeProvider<FranchiseContainerOutputScope>(
        holder: ScopeStateHolder(ScopeStateAvailable(scope: scope)),
        child: MaterialApp(
          home: const Scaffold(body: Text('List')),
          initialRoute: '/franchise',
          routes: {
            '/franchise': (_) => const AdaptiveScope(child: FranchiseScreen()),
          },
        ),
      ),
    ),
  );
  return scope;
}

Widget _appScope(Widget child) => ScopeProvider<AppContainerOutputScope>(
  holder: ScopeStateHolder(ScopeStateAvailable(scope: _App())),
  child: child,
);

class _App extends Fake implements AppContainerOutputScope {
  @override
  AppConfig get appConfig => const AppConfigImpl(urlConfig: AppUrlConfigImpl());
}

class _FranchiseScope extends Fake implements FranchiseContainerOutputScope {
  @override
  final _FranchiseSM franchiseSM;
  @override
  final _FranchiseWM franchiseWM = _FranchiseWM();

  _FranchiseScope(FranchiseState state) : franchiseSM = _FranchiseSM(state);
}

class _FranchiseSM extends Fake implements FranchiseSM {
  @override
  final FranchiseState state;
  @override
  Stream<FranchiseState> get stream => const Stream.empty();

  _FranchiseSM(this.state);
}

class _FranchiseWM extends Fake implements IFranchiseWM {
  int readCount = 0;

  @override
  void read() => readCount++;
}

FranchiseState _franchise(List<AnimeFranchiseReleaseModel> parts) =>
    FranchiseState.success(
      animeFranchise: AnimeFranchiseModel(
        id: 'franchise',
        name: 'Лес',
        nameEnglish: 'Forest',
        firstYear: 2020,
        lastYear: 2022,
        totalReleases: parts.length,
        totalEpisodes: parts.length,
        totalDurationInSeconds: 100,
        image: const PosterPreviewModel(
          optimized: PosterPreviewOptimizedModel(),
        ),
        franchiseReleases: parts,
      ),
    );

AnimeFranchiseReleaseModel _part(int order) => AnimeFranchiseReleaseModel(
  id: 'franchise-$order',
  sortOrder: order,
  releaseId: order,
  franchiseId: 'franchise',
  release: discoveryRelease(order),
);
