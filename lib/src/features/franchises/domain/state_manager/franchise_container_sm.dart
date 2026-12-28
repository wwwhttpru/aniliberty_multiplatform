import 'dart:async';
import 'dart:collection';

import 'package:aniliberty_multiplatform/src/features/franchises/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/router/franchises_route.dart';
import 'package:rxdart/rxdart.dart';
import 'package:yx_navigation/yx_navigation.dart' as navigation;
import 'package:yx_scope/yx_scope.dart';
import 'package:yx_state/yx_state.dart';

typedef FranchiseContainerState = Map<String, FranchiseContainerHolder>;

/// Keeps a single scope alive per franchise until its last route is removed.
class FranchiseContainerSM extends StateManager<FranchiseContainerState>
    implements AsyncLifecycle {
  final FranchisesContainerOutputScope _parent;
  final navigation.RouteNodeReadable _nodeReadable;
  final FranchisesRoute _route;

  StreamSubscription<void>? _onRouteNodeSub;

  FranchiseContainerSM({
    required this._route,
    required this._parent,
    required this._nodeReadable,
  }) : super(const {});

  @override
  Future<void> init() {
    _onRouteNodeSub ??= _nodeReadable.stream
        .startWith(_nodeReadable.state)
        .distinct()
        .listen(_onRouteNode);

    return Future<void>.value();
  }

  @override
  Future<void> dispose() async {
    await _onRouteNodeSub?.cancel();
    _onRouteNodeSub = null;
    await _syncHolders(const {});
    await close();
  }

  void _onRouteNode(navigation.RouteNode? routeNode) {
    final active = <String>{};
    routeNode?.traverse(
      (node) {
        final id = _route.getFranchiseIDFromMap(node.arguments);
        if (id != null) active.add(id);
        return false;
      },
      predicate: (node) => node.route == _route.franchise,
    );
    unawaited(_syncHolders(active));
  }

  Future<void> _syncHolders(Set<String> active) => handle((emit) async {
    final current = state.keys.toSet();
    final holders = Map<String, FranchiseContainerHolder>.from(state);
    for (final id in current.difference(active)) {
      await holders.remove(id)?.drop();
    }
    for (final id in active.difference(current)) {
      final holder = FranchiseContainerHolder();
      await holder.create(
        FranchiseContainerInputScope(
          repository: _parent.repository,
          franchiseId: id,
        ),
      );
      holders[id] = holder;
    }
    emit(UnmodifiableMapView(holders));
  });
}
