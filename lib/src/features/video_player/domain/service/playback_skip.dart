import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/episode.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/playback_preferences.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/playback_session.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/state_manager/title_episode_sm.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/state_manager/video_player_sm.dart';

typedef SkipPrompt = ({Skips segment, int? seconds});

/// A countdown is suspended on pause or buffering and can be cancelled for
/// this segment. Rewinding after a skip lets the viewer watch the scene.
final class PlaybackSkip {
  final VideoPlayerInfoSM _info;
  final TitleEpisodeSM _title;
  final PlaybackPreferences _preferences;
  final Future<void> Function(Duration) _seek;
  final _prompts = StreamController<SkipPrompt?>.broadcast();
  final _handled = <Skips>{};
  StreamSubscription<VideoPlayerState>? _playback;
  StreamSubscription<PlaybackOptions>? _settings;
  Timer? _timer;
  SkipPrompt? _prompt;

  PlaybackSkip({
    required this._info,
    required this._title,
    required this._preferences,
    required this._seek,
  });

  SkipPrompt? get prompt => _prompt;
  Stream<SkipPrompt?> get prompts => _prompts.stream;

  Future<void> init() async {
    _playback = _info.stream.listen(_update);
    _settings = _preferences.settings.stream
        .map((state) => state.value)
        .distinct()
        .listen((_) => _update(_info.state));
    _update(_info.state);
  }

  void _update(VideoPlayerState state) {
    final episode = _title.state.episodeOrNull;
    final options = _preferences.value;
    if (episode != null &&
        state.isInitialized &&
        !state.hasError &&
        !state.isCompleted) {
      for (final (segment, enabled) in [
        (episode.opening, options[PlaybackOption.skipOpening]),
        (episode.ending, options[PlaybackOption.skipEnding]),
      ]) {
        if (segment == null ||
            segment.startSec < 0 ||
            state.position.inSeconds < segment.startSec ||
            state.position.inSeconds >= segment.stopSec ||
            state.duration.inSeconds < segment.stopSec) {
          continue;
        }

        final automatic = enabled && !_handled.contains(segment);
        final immediate = options[PlaybackOption.skipImmediately];
        if (_prompt?.segment != segment) _stop();
        final remaining = automatic && !immediate
            ? _prompt?.seconds ?? 5
            : null;
        _show((segment: segment, seconds: remaining));

        if (!automatic || !state.isPlaying || state.isBuffering) {
          _stop();
        } else if (immediate) {
          skip();
        } else {
          _timer ??= Timer.periodic(const Duration(seconds: 1), _tick);
        }
        return;
      }
    }
    _stop();
    _show(null);
  }

  void _tick(Timer timer) {
    final current = _prompt;
    final seconds = current?.seconds;
    if (current == null || seconds == null) {
      _stop();
    } else if (seconds <= 1) {
      skip();
    } else {
      _show((segment: current.segment, seconds: seconds - 1));
    }
  }

  void _show(SkipPrompt? next) {
    if (next == _prompt) return;
    _prompt = next;
    _prompts.add(next);
  }

  void cancel() {
    final current = _prompt;
    if (current == null) return;
    _handled.add(current.segment);
    _stop();
    _show((segment: current.segment, seconds: null));
  }

  void skip() {
    final current = _prompt;
    if (current == null) return;
    cancel();
    unawaited(_seek(Duration(seconds: current.segment.stopSec)));
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> dispose() async {
    _stop();
    await _playback?.cancel();
    await _settings?.cancel();
    _stop();
    await _prompts.close();
  }
}
