import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/app/app.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/franchises.dart';
import 'package:aniliberty_multiplatform/src/features/settings/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_navigation/yx_navigation.dart';
import 'package:yx_navigation_flutter/yx_navigation_flutter.dart';
import 'package:yx_scope/yx_scope.dart';
import 'package:yx_scope_flutter/yx_scope_flutter.dart';

void main() {
  testWidgets(
    'a linked franchise page starts at row eleven and keeps search after resetting the route',
    (tester) async {
      const route = FranchisesRoute();
      final manager = RouteNodeStateManager(
        routeNode: const YxRoute(id: 'root').toNode(
          children: [
            route.franchises.toNode(arguments: {'page': '2'}),
          ],
        ),
      );
      addTearDown(manager.close);
      final scope = _Scope();
      addTearDown(scope.franchisesAllSM.close);
      final resolver = RouteDeclarationResolver(
        declarations: const FranchisesNavigationModule(route: route)
            .declarations,
      );
      final delegate = YxRouterDelegate(
        stateManager: manager,
        routeNodeBuilder: BaseRouteNodeBuilder(
          routeDeclarationResolver: resolver,
        ),
      );
      addTearDown(delegate.dispose);
      await tester.pumpWidget(
        AdaptiveScope(
          child: ScopeProvider<AppContainerOutputScope>(
            holder: ScopeStateHolder(
              ScopeState.available(scope: _App(manager)),
            ),
            child: ScopeProvider<FranchisesContainerOutputScope>(
              holder: ScopeStateHolder(ScopeState.available(scope: scope)),
              child: AppMaterialContext(
                routerConfig: RouterConfig<RouteNode>(
                  routerDelegate: delegate,
                  backButtonDispatcher: RootBackButtonDispatcher(),
                ),
                language: AppLanguage.ru,
                themeMode: AppThemeMode.dark,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Страница 2'), findsOneWidget);
      expect(find.text('Title 11'), findsOneWidget);
      expect(find.text('Title 01'), findsNothing);
      await tester.tap(find.text('Показать предыдущие'));
      await tester.pumpAndSettle();
      expect(find.text('Title 01'), findsOneWidget);
      expect(find.text('Показать предыдущие'), findsNothing);
      await tester.enterText(find.byType(TextField), 'Title 01');
      await tester.pumpAndSettle();
      expect(manager.state.findByRoute(route.franchises)?.arguments, isEmpty);
      expect(find.text('Найдено: 1'), findsOneWidget);
      expect(find.text('Страница 2'), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        'Title 01',
      );
    },
  );
}

class _App extends Fake
    implements
        AppContainerOutputScope,
        NavigationContainerOutputScope,
        ModuleNavigationContainer {
  @override
  final NavigationController navigationController;
  _App(this.navigationController);
  @override
  ModuleNavigationContainer get moduleNavigationContainer => this;
  @override
  NavigationContainerOutputScope get navigationScope => this;
  @override
  AppConfig get appConfig => const AppConfigImpl(urlConfig: AppUrlConfigImpl());
}

class _Scope extends Fake implements FranchisesContainerOutputScope {
  @override
  final FranchisesSM franchisesAllSM = FranchisesSM(repository: _Repository());
  @override
  late final IFranchisesAllWM franchisesAllWM = FranchisesAllWM(
    franchisesSM: franchisesAllSM,
  );
}

class _Repository extends Fake implements IFranchisesRepository {
  @override
  Future<AnimeFranchisesModel> readFranchisesFromNetwork() async =>
      AnimeFranchisesModel(
        franchises: [
          for (var index = 1; index <= 25; index++)
            AnimeFranchiseModel(
              id: '$index',
              name: 'Title ${index.toString().padLeft(2, '0')}',
              nameEnglish: 'Name $index',
              totalReleases: 2,
              totalDurationInSeconds: 100,
              totalEpisodes: 8,
              firstYear: 2020,
              lastYear: 2022,
              image: const PosterPreviewModel(
                optimized: PosterPreviewOptimizedModel(),
              ),
            ),
        ],
      );
}
