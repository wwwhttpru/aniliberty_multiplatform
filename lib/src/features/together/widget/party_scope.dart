import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/scope/releases_scope.dart';
import 'package:aniliberty_multiplatform/src/features/together/widget/party_controller.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/playback_session.dart';
import 'package:flutter/widgets.dart';

class PartyScope extends StatefulWidget {
  final Widget child;
  const PartyScope({required this.child, super.key});

  static PartyController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Provider>()?.controller;

  @override
  State<PartyScope> createState() => _PartyScopeState();
}

class _PartyScopeState extends State<PartyScope> {
  late final PartyController _controller;

  @override
  void initState() {
    super.initState();
    _controller = PartyController(
      repository: AuthScope.containerOf(context, listen: false).createParty,
      navigate: ReleasesScope.navigationInteractorOf(
        context,
        listen: false,
      ).openEpisode,
    );
  }

  @override
  Widget build(BuildContext context) => AuthStateListener(
    listenWhen: (before, after) =>
        before.isAuthenticated != after.isAuthenticated,
    listener: (_, _) => unawaited(_controller.leave()),
    child: _Provider(controller: _controller, child: widget.child),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

class _Provider extends InheritedWidget {
  final PartyController controller;
  const _Provider({required this.controller, required super.child});
  @override
  bool updateShouldNotify(_Provider oldWidget) =>
      oldWidget.controller != controller;
}

/// The stable room outlives each individual HLS session and quality switch.
class PartyPlayback extends StatefulWidget {
  final String episodeId;
  final PlaybackSession player;
  final Widget child;
  const PartyPlayback({
    required this.episodeId,
    required this.player,
    required this.child,
    super.key,
  });

  @override
  State<PartyPlayback> createState() => _PartyPlaybackState();
}

class _PartyPlaybackState extends State<PartyPlayback> {
  PartyController? _controller;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = PartyScope.maybeOf(context);
    if (_controller == controller) return;
    _controller?.detach(widget.player);
    _controller = controller;
    controller?.attach(widget.episodeId, widget.player);
  }

  @override
  void didUpdateWidget(PartyPlayback oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.player == oldWidget.player &&
        widget.episodeId == oldWidget.episodeId) {
      return;
    }
    _controller?.detach(oldWidget.player);
    _controller?.attach(widget.episodeId, widget.player);
  }

  @override
  void dispose() {
    _controller?.detach(widget.player);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
