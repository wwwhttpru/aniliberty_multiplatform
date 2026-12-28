import 'package:aniliberty_multiplatform/src/features/franchises/franchises.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yx_navigation/yx_navigation.dart';

void main() {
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
