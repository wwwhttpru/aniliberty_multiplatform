import 'package:aniliberty_multiplatform/src/core/adaptive/adaptive_scope.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/franchises.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_navigation/yx_navigation.dart';

void main() {
  testWidgets('a malformed franchise link offers a working way back', (
    tester,
  ) async {
    const route = FranchisesRoute();
    const module = FranchisesNavigationModule(route: route);
    final declaration = module.declarations
        .where((entry) => entry.route == route.franchise)
        .singleOrNull;
    if (declaration == null) fail('Franchise route is missing');
    final invalid = route.franchise.toNode(
      arguments: {route.franchiseId: '../bad'},
    );
    await tester.pumpWidget(
      MaterialApp(
        home: const Text('Home'),
        initialRoute: '/invalid',
        routes: {
          '/invalid': (context) => AdaptiveScope(
            child: declaration.routeBuilder.builder(context, invalid),
          ),
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Некорректная ссылка на франшизу'), findsOneWidget);
    await tester.tap(find.text('Назад'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    final context = tester.element(find.text('Home'));
    final node = route.franchise.toNode(
      arguments: {route.franchiseId: 'part-one'},
    );
    expect(
      declaration.routeBuilder.builder(context, node),
      isA<FranchiseScope>(),
    );
  });

  test(
    'only valid franchise details create scopes and teardown drops them',
    () async {
      const route = FranchisesRoute();
      final manager = RouteNodeStateManager(
        routeNode: const YxRoute(id: 'feed-tab').toNode(
          children: [
            for (final id in ['part-one', 'part-one', '', '../bad'])
              route.franchise.toNode(arguments: {route.franchiseId: id}),
          ],
        ),
      );
      addTearDown(manager.close);
      final scopes = FranchiseContainerSM(
        route: route,
        parent: _Parent(),
        nodeReadable: manager,
      );
      final initialized = scopes.stream.firstWhere((state) => state.isNotEmpty);
      await scopes.init();
      final records = await initialized;
      expect(records.keys, ['part-one']);
      final holder = records['part-one'];
      expect(holder?.scope, isNotNull);
      await scopes.dispose();
      expect(holder?.scope, isNull);
    },
  );
}

class _Parent extends Fake implements FranchisesContainerOutputScope {
  @override
  final IFranchisesRepository repository = _Repository();
}

class _Repository extends Fake implements IFranchisesRepository {}
