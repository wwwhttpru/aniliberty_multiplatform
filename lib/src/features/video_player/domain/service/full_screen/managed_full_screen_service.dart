import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/video_player/domain/service/full_screen/i_full_screen_service.dart';
import 'package:meta/meta.dart';

/// Serializes platform calls so an exit during a pending orientation or
/// browser request cannot leave the app fullscreen after the player closes.
abstract base class ManagedFullScreenService implements IFullScreenService {
  Future<void>? _pending;
  bool _enteredFromPlayer = false;
  bool _disposed = false;

  @protected
  Future<void> enterPlatformFullscreen();
  @protected
  Future<void> exitPlatformFullscreen();
  @protected
  Future<void> disposePlatform();

  @protected
  void onExternalExit() => _enteredFromPlayer = false;

  Future<void> _serialize(Future<void> Function() action) async {
    final previous = _pending;
    final done = Completer<void>();
    _pending = done.future;
    try {
      if (previous != null) await previous;
      if (!_disposed) await action();
    } finally {
      if (identical(_pending, done.future)) _pending = null;
      done.complete();
    }
  }

  @override
  Future<void> toggleFullscreen() =>
      _serialize(() => isFullscreen ? _exit() : _enter());

  @override
  Future<void> enterFullscreen() => _serialize(_enter);

  Future<void> _enter() async {
    if (!isFullscreenSupported || isFullscreen) return;
    _enteredFromPlayer = true;
    try {
      await enterPlatformFullscreen();
    } on Object {
      // Orientation and immersive mode may be separate platform calls.
      await _exit();
      rethrow;
    }
  }

  @override
  Future<void> exitFullscreen() => _serialize(_exit);

  Future<void> _exit() async {
    if (!isFullscreenSupported) return;
    await exitPlatformFullscreen();
    _enteredFromPlayer = false;
  }

  @override
  Future<void> restoreWindow() => _serialize(_restore);

  Future<void> _restore() async {
    if (_enteredFromPlayer) await _exit();
  }

  @override
  Future<void> dispose() => _serialize(() async {
    _disposed = true;
    try {
      await _restore();
    } finally {
      await disposePlatform();
    }
  });
}
