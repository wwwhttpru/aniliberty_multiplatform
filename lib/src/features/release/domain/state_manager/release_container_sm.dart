import 'dart:async';
import 'dart:collection';

import 'package:aniliberty_multiplatform/src/features/release/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/release/domain/interactor/interactor.dart';
import 'package:aniliberty_multiplatform/src/features/release/domain/repository/repository.dart';
import 'package:aniliberty_multiplatform/src/features/release/router/router.dart';
import 'package:rxdart/rxdart.dart';
import 'package:yx_navigation/yx_navigation.dart' as navigation;
import 'package:yx_state/yx_state.dart';

typedef ReleaseContainerState = Map<String, ReleaseContainerHolder>;

class ReleaseContainerSM extends StateManager<ReleaseContainerState> {
  final IReleaseRepository _repository;
  final IReleasesNavigationInteractor _navigationInteractor;
  final navigation.RouteNodeReadable _nodeReadable;
  final ReleaseRoute _route;

  StreamSubscription<void>? _onRouteNodeSub;

  ReleaseContainerSM({
    required this._route,
    required this._repository,
    required this._navigationInteractor,
    required this._nodeReadable,
  }) : super(const {});

  Future<void> init() {
    _onRouteNodeSub ??= _nodeReadable.stream
        .startWith(_nodeReadable.state)
        .distinct()
        .listen(_onRouteNode);

    return Future<void>.value();
  }

  @override
  Future<void> close() async {
    await _onRouteNodeSub?.cancel();
    _onRouteNodeSub = null;
    await _syncHolders(const {});
    return super.close();
  }

  /// Multiple routes with the same alias share a holder until the last pop.
  void _onRouteNode(navigation.RouteNode? routeNode) {
    final active = <String>{};
    routeNode?.traverse(
      (node) {
        final aliasOrId = _route.getAliasOrIDFromMap(node.arguments);
        if (aliasOrId != null) active.add(aliasOrId);
        return false;
      },
      predicate: (node) => node.route == _route.release,
    );
    unawaited(_syncHolders(active));
  }

  Future<void> _syncHolders(Set<String> active) => handle((emit) async {
    final current = state.keys.toSet();
    final holders = Map<String, ReleaseContainerHolder>.from(state);
    for (final key in current.difference(active)) {
      await holders.remove(key)?.drop();
    }
    for (final key in active.difference(current)) {
      final holder = ReleaseContainerHolder();
      await holder.create(
        ReleaseContainerInputScope(
          releaseRepository: _repository,
          navigationInteractor: _navigationInteractor,
          aliasOrId: key,
        ),
      );
      holders[key] = holder;
    }
    emit(UnmodifiableMapView(holders));
  });
}
