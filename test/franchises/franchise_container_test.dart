import 'package:aniliberty_multiplatform/src/features/franchises/franchises.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yx_navigation/yx_navigation.dart';

void main() {
  test('closing the manager drops all open franchise scopes', () async {
    const route = FranchisesRoute();
    final manager = RouteNodeStateManager(
      routeNode: const YxRoute(id: 'feed-tab').toNode(
        children: [
          for (final id in ['part-one', 'part-two'])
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
    final holders = await initialized;
    expect(holders, hasLength(2));
    expect(
      holders.values.map((holder) => holder.scope),
      everyElement(isNotNull),
    );

    await scopes.close();

    expect(holders.values.map((holder) => holder.scope), everyElement(isNull));
    expect(scopes.state, isEmpty);
    expect(scopes.isClosed, isTrue);
  });
}

class _Parent extends Fake implements FranchisesContainerOutputScope {
  @override
  final IFranchisesRepository repository = _Repository();
}

class _Repository extends Fake implements IFranchisesRepository {}
