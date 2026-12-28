import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/playback_session.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/player_hls.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/video_quality.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/state_manager/video_player_controller_manager.dart';
import 'package:meta/meta.dart';

/// The API exposes separate HLS playlists. Reopening one costs a short pause,
/// so only switch after sustained evidence, never after a single short stall.
final class AdaptivePlayback {
  final VideoPlayerControllerManager _controller;
  Timer? _timer;
  AdaptiveQuality? _policy;

  AdaptivePlayback(this._controller);

  Future<void> start(
    PlayerHls hls,
    VideoQuality initial,
    Duration? resume,
  ) async {
    cancel();
    final policy = _policy = AdaptiveQuality(hls, initial);
    await _open(policy, resume);
  }

  Future<void> _open(AdaptiveQuality policy, Duration? position) async {
    _timer?.cancel();
    while (identical(policy, _policy)) {
      final uri = policy.current.streamUri(policy.hls);
      if (uri == null) return;
      await _controller.setHlsUri(uri, position: position);
      if (!identical(policy, _policy)) return;
      if (_controller.state.isSuccess) {
        _timer = Timer.periodic(const Duration(seconds: 1), (_) => sample());
        return;
      }
      if (!policy.onFailure()) return;
    }
  }

  @visibleForTesting
  Future<void> sample() async {
    final policy = _policy;
    if (policy == null) return;
    final value = _controller.state.maybeController?.value;
    if (value == null) {
      _timer?.cancel();
      if (_controller.state.isError && policy.onFailure()) {
        await _open(policy, null);
      }
    } else if (policy.sample(value)) {
      await _open(policy, null);
    }
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    _policy = null;
  }
}

/// One policy per explicit selection. Failed variants remain excluded until
/// the viewer retries or switches episodes, preventing quality oscillation.
final class AdaptiveQuality {
  static const _ordered = [VideoQuality.sd, VideoQuality.hd, VideoQuality.fhd];
  final PlayerHls hls;
  final _excluded = <VideoQuality>{};
  VideoQuality _current;
  bool _allowUpgrade = true;
  int _buffering = 0;
  int _stable = 0;
  int _recentStall = 0;
  Duration? _lastPosition;

  AdaptiveQuality(this.hls, this._current);

  VideoQuality get current => _current;

  bool _available(VideoQuality quality) =>
      !_excluded.contains(quality) && quality.streamUri(hls) != null;

  VideoQuality? get _lower => _ordered
      .takeWhile((quality) => quality != _current)
      .where(_available)
      .lastOrNull;

  VideoQuality? get _higher => _ordered
      .skipWhile((quality) => quality != _current)
      .skip(1)
      .where(_available)
      .firstOrNull;

  bool onFailure() => _switch(_lower ?? _higher, excludeCurrent: true);

  /// Returns true only when the caller must open another playlist.
  bool sample(VideoPlayerState value) {
    if (!value.isInitialized ||
        !value.isPlaying ||
        value.isCompleted ||
        value.hasError) {
      _reset();
      return false;
    }

    final previous = _lastPosition;
    _lastPosition = value.position;
    if (previous != null &&
        (value.position - previous).abs() > const Duration(seconds: 4)) {
      _reset();
      return false;
    }
    if (_recentStall > 0) _recentStall--;
    if (value.isBuffering) {
      _stable = 0;
      _buffering++;
      if (_buffering >= 8 || (_recentStall > 0 && _buffering >= 3)) {
        return _switch(_lower, excludeCurrent: true);
      }
      return false;
    }

    if (_buffering >= 3) _recentStall = 45;
    _buffering = 0;
    final growing = previous != null && value.position > previous;
    if (!growing || value.bufferedAhead < const Duration(seconds: 30)) {
      _stable = 0;
      return false;
    }
    _stable++;
    if (_allowUpgrade &&
        _stable >= 60 &&
        value.duration - value.position > const Duration(minutes: 2)) {
      return _switch(_higher, excludeCurrent: false);
    }
    return false;
  }

  bool _switch(VideoQuality? next, {required bool excludeCurrent}) {
    if (next == null) return false;
    if (excludeCurrent) {
      _excluded.add(_current);
      _allowUpgrade = false;
    }
    _current = next;
    _reset();
    return true;
  }

  void _reset() {
    _stable = 0;
    _buffering = 0;
    _recentStall = 0;
    _lastPosition = null;
  }
}
