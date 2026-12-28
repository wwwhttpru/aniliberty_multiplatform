import 'dart:async';

import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/widget/scope/scope.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class HideControlOverlay extends StatefulWidget {
  /// Controls to display.
  final Widget controls;
  final bool tvMode;

  /// Additional controls to display.
  final List<Widget> additionalControls;

  /// Child widget to display.
  final Widget child;

  const HideControlOverlay({
    required this.controls,
    required this.tvMode,
    required this.additionalControls,
    required this.child,
    super.key,
  });

  @override
  State<HideControlOverlay> createState() => _HideControlOverlayState();
}

class _HideControlOverlayState extends State<HideControlOverlay> {
  /// Delay to hide controls.
  Duration get _hideDelay => widget.tvMode
      ? const Duration(seconds: 6)
      : context.readPlatformType.isMobile
      ? const Duration(seconds: 2)
      : const Duration(seconds: 3);

  /// Notifier to control the visibility of the controls.
  late final ValueNotifier<bool> _visible;

  /// Stream to listen to the info state of the video.
  late VideoPlayerInfoSM _infoSM;

  /// Stream to listen to the playing state of the video.
  late StreamSubscription<bool> _isPlayingSubscription;

  /// Current playing state of the video.
  late bool _isPlaying;

  /// Current route of the video player.
  late bool _isCurrentRoute;

  /// Timer to hide controls after a delay.
  Timer? _timer;
  final _remoteFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _visible = ValueNotifier(true);
    _infoSM = PlayerEpisodeScope.infoSMOf(
      context,
      listen: false,
    );
    _isPlayingSubscription = _createIsPlayingSubscription();
    _isPlaying = _infoSM.state.isPlaying;
    _isCurrentRoute = true;
    _startHideTimer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final isCurrentRoute = ModalRoute.isCurrentOf(context) ?? true;
    if (isCurrentRoute != _isCurrentRoute) {
      _isCurrentRoute = isCurrentRoute;
      // If route became inactive, show controls and cancel the timer.
      if (!_isCurrentRoute) {
        _timer?.cancel();
        _timer = null;
        _visible.value = true;
      } else {
        // If route became active, start the timer if needed.
        _startHideTimer();
      }
    }

    final infoSM = PlayerEpisodeScope.infoSMOf(context);
    if (infoSM != _infoSM) {
      _infoSM = infoSM;
      unawaited(_isPlayingSubscription.cancel());
      _isPlayingSubscription = _createIsPlayingSubscription();
      _isPlaying = _infoSM.state.isPlaying;
      _visible.value = true;
      _startHideTimer();
    }
  }

  @override
  void dispose() {
    unawaited(_isPlayingSubscription.cancel());
    _timer?.cancel();
    _visible.dispose();
    _remoteFocus.dispose();
    super.dispose();
  }

  /// Creates a subscription to listen to the playing state of the video.
  StreamSubscription<bool> _createIsPlayingSubscription() {
    final stream = _infoSM.stream.map((state) => state.isPlaying).distinct();
    return stream.listen(_onIsPlayingChanged);
  }

  /// Handles the change of the playing state of the video.
  ///
  /// [isPlaying] - the new playing state of the video.
  void _onIsPlayingChanged(bool isPlaying) {
    if (!mounted || _isPlaying == isPlaying) {
      return;
    }
    _isPlaying = isPlaying;
    if (_isPlaying) {
      _startHideTimer();
    } else {
      _showControls();
    }
  }

  void _startHideTimer() {
    // Don't start the timer if the video is paused or route is not current.
    if (!_isPlaying || !_isCurrentRoute) {
      return;
    }

    _timer?.cancel();
    _timer = Timer(_hideDelay, _onTimerTick);
  }

  void _onTimerTick() {
    // Don't hide controls if route is not current, video is paused, or widget is disposed.
    if (!mounted || !_isPlaying || !_isCurrentRoute) {
      return;
    }
    _visible.value = false;
    if (widget.tvMode) _remoteFocus.requestFocus();
  }

  void _showControls() {
    _timer?.cancel();
    _timer = null;

    _visible.value = true;

    // Start the timer only if the video is playing.
    if (_isPlaying) {
      _startHideTimer();
    }
  }

  /// Handles the pointer down event.
  void _onPointerDown() => _showControls();

  /// Handles the pointer move event.
  void _onPointerMove() => _showControls();

  /// Handles the pointer hover event.
  void _onPointerHover() => _showControls();

  /// Handles the pointer up event.
  void _onPointerUp() => _startHideTimer();

  void _toggleControls() {
    if (!_visible.value || !_isPlaying) {
      _showControls();
      return;
    }
    _timer?.cancel();
    _visible.value = false;
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (!widget.tvMode || event is! KeyDownEvent) return KeyEventResult.ignored;
    final visible = _visible.value;
    _showControls();
    if (visible) return KeyEventResult.ignored;

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.space) {
      final control = PlayerEpisodeScope.controlWMOf(context, listen: false);
      unawaited(control.playOrPause());
      return KeyEventResult.handled;
    }
    return {
          LogicalKeyboardKey.arrowRight,
          LogicalKeyboardKey.arrowLeft,
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.arrowUp,
        }.contains(key)
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _remoteFocus,
    canRequestFocus: widget.tvMode,
    skipTraversal: true,
    onKeyEvent: _onKeyEvent,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: widget.tvMode ? (_) => _onPointerDown() : null,
          onPointerMove: widget.tvMode ? (_) => _onPointerMove() : null,
          onPointerUp: (_) => _onPointerUp(),
          onPointerHover: (_) => _onPointerHover(),
          child: widget.tvMode
              ? widget.child
              : _GestureSurface(
                  onTap: _toggleControls,
                  onInteraction: _showControls,
                  child: widget.child,
                ),
        ),
        ...widget.additionalControls,
        ValueListenableBuilder(
          valueListenable: _visible,
          builder: (context, isShowControls, child) => AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: child,
            ),
            child: isShowControls ? child : const SizedBox.shrink(),
          ),
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) => _onPointerDown(),
            onPointerMove: (_) => _onPointerMove(),
            onPointerHover: (_) => _onPointerHover(),
            child: widget.controls,
          ),
        ),
      ],
    ),
  );
}

/// Sits below the controls so buttons and the timeline own their gestures.
class _GestureSurface extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final VoidCallback onInteraction;
  const _GestureSurface({
    required this.child,
    required this.onTap,
    required this.onInteraction,
  });

  @override
  State<_GestureSurface> createState() => _GestureSurfaceState();
}

class _GestureSurfaceState extends State<_GestureSurface> {
  static const _edge = 0.35;
  static const _holdDelay = Duration(milliseconds: 450);
  static const _millisecondsPerPixel = 250;

  double _doubleTapX = 0;
  Completer<void>? _hold;
  ({double x, Duration position, Duration duration})? _drag;
  Duration? _preview;
  String? _hint;
  Timer? _hintTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.isCurrentOf(context) == false) {
      _reset();
    }
  }

  void _reset() {
    _hintTimer?.cancel();
    _hold?.complete();
    _hold = null;
    _drag = null;
    _preview = null;
    _hint = null;
  }

  @override
  void dispose() {
    _reset();
    super.dispose();
  }

  void _onDoubleTap() {
    final width = context.size?.width ?? 0;
    if (width <= 0) return;
    final control = PlayerEpisodeScope.controlWMOf(context, listen: false);
    final fraction = _doubleTapX / width;
    widget.onInteraction();
    if (fraction < _edge) {
      unawaited(control.seekPrev());
      _flash('−10 с');
    } else if (fraction > 1 - _edge) {
      unawaited(control.seekNext());
      _flash('+10 с');
    } else {
      unawaited(control.toggleFullscreen());
    }
  }

  void _flash(String message) {
    _hintTimer?.cancel();
    setState(() => _hint = message);
    _hintTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _hint = null);
    });
  }

  void _startHold(LongPressStartDetails details) {
    final scope = PlayerEpisodeScope.containerOf(context, listen: false);
    if (!scope.infoSM.state.isPlaying || _hold != null) return;
    final held = Completer<void>();
    _hintTimer?.cancel();
    setState(() {
      _hold = held;
      _hint = '2×';
    });
    unawaited(scope.controlWM.boostWhile(held.future));
  }

  void _endHold() {
    final held = _hold;
    if (held == null) return;
    held.complete();
    setState(() {
      _hold = null;
      _hint = null;
    });
  }

  void _startDrag(DragStartDetails details) {
    final value = PlayerEpisodeScope.infoSMOf(context, listen: false).state;
    if (!value.isInitialized || value.duration <= Duration.zero) return;
    _hintTimer?.cancel();
    _hint = null;
    _drag = (
      x: details.localPosition.dx,
      position: value.position,
      duration: value.duration,
    );
    widget.onInteraction();
  }

  void _dragTo(DragUpdateDetails details) {
    final start = _drag;
    if (start == null) return;
    final delta = ((details.localPosition.dx - start.x) * _millisecondsPerPixel)
        .round();
    final target = (start.position.inMilliseconds + delta).clamp(
      0,
      start.duration.inMilliseconds,
    );
    setState(() => _preview = Duration(milliseconds: target));
    widget.onInteraction();
  }

  void _endDrag({required bool commit}) {
    final target = _preview;
    _drag = null;
    if (target == null) return;
    setState(() => _preview = null);
    if (commit) {
      final control = PlayerEpisodeScope.controlWMOf(context, listen: false);
      unawaited(control.seekTo(target));
    }
  }

  String _timestamp(Duration value) {
    final minutes = value.inMinutes.toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    final label = preview == null ? _hint : _timestamp(preview);
    return RawGestureDetector(
      gestures: {
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(duration: _holdDelay),
              (recognizer) => recognizer
                ..onLongPressStart = _startHold
                ..onLongPressCancel = _endHold
                ..onLongPressEnd = (_) => _endHold(),
            ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onDoubleTapDown: (details) => _doubleTapX = details.localPosition.dx,
        onDoubleTap: _onDoubleTap,
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: _startDrag,
        onHorizontalDragUpdate: _dragTo,
        onHorizontalDragCancel: () => _endDrag(commit: false),
        onHorizontalDragEnd: (_) => _endDrag(commit: true),
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerCancel: (_) {
            // An accepted drag can still receive onHorizontalDragEnd after
            // system cancellation. Discard its preview before that callback.
            _endDrag(commit: false);
            _endHold();
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              widget.child,
              if (label != null)
                IgnorePointer(
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        child: Text(
                          label,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
