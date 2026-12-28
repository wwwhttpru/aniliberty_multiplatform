import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/together/domain/watch_party.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/playback_session.dart';
import 'package:flutter/foundation.dart';

/// Lives above the navigator so switching episodes keeps the same room.
/// A joined guest follows the host only while the player is open.
final class PartyController extends ChangeNotifier {
  final WatchPartyRepository Function() _repository;
  final void Function(String) _navigate;
  final int Function() _now;
  PartySession? _session;
  StreamSubscription<PartyEvent>? _events;
  Timer? _timer;
  PlaybackSession? _player;
  String? _episode;
  PartyState? _state;
  PartyState? _sent;
  int _revision = 0;
  bool _disposed = false;
  int? _syncing;
  bool _busy = false;
  bool _hosting = false;
  bool _following = true;
  String? _notice;
  Map<String, String> _members = const {};

  PartyController({
    required this._repository,
    required this._navigate,
    int Function()? now,
  }) : _now = now ?? _milliseconds;

  static int _milliseconds() => DateTime.now().millisecondsSinceEpoch;

  bool get busy => _busy;
  bool get hosting => _hosting;
  bool get following => _following;
  String? get code => _session?.room.code;
  String? get notice => _notice;
  String? get episodeId => _state?.episodeId;
  Iterable<String> get members => _members.values;

  Future<Invitation> preview(String code) => _repository().preview(code);

  Future<void> start(String id) => _enter(id, host: true);
  Future<void> join(String code) => _enter(code, host: false);

  Future<void> _enter(String value, {required bool host}) async {
    if (_busy || _session != null || _disposed) return;
    final revision = ++_revision;
    _notice = null;
    _busy = true;
    notifyListeners();
    try {
      final repository = _repository();
      final session = host
          ? await repository.create(value)
          : await repository.join(value);
      if (_disposed || revision != _revision) {
        await session.connection.close(endRoom: host);
        return;
      }
      _session = session;
      _hosting = host;
      _state = session.room.state;
      _following = true;
      _events = session.connection.events.listen(
        _handle,
        onError: _lost,
        onDone: _disconnected,
      );
      _timer = Timer.periodic(const Duration(milliseconds: 500), _tick);
      if (!host) _navigate(session.room.state.episodeId);
      unawaited(_sync());
    } on Exception catch (error) {
      if (revision == _revision) _notice = failureText(error);
    } finally {
      if (!_disposed && revision == _revision) {
        _busy = false;
        notifyListeners();
      }
    }
  }

  static String failureText(Object error) =>
      error is PartyFailure ? error.message : PartyFailure.unavailable.message;

  void _handle(PartyEvent event) {
    if (_disposed || _session == null) return;
    switch (event) {
      case PartyMembers(:final names):
        _members = names;
        notifyListeners();
      case PartyEnded():
        unawaited(leave(reason: 'Ведущий завершил просмотр'));
      case PartyUpdated(:final state):
        if (_hosting || state.sequence <= (_state?.sequence ?? -1)) return;
        _state = state;
        if (_following && _player != null && _episode != state.episodeId) {
          _navigate(state.episodeId);
        }
        notifyListeners();
        unawaited(_sync());
    }
  }

  void _tick(Timer timer) => unawaited(_sync());

  void attach(String id, PlaybackSession player) {
    _episode = id;
    _player = player;
    _sent = null;
    final target = episodeId;
    if (_following && !_hosting && target != null && id != target) {
      scheduleMicrotask(() {
        if (!_disposed &&
            identical(_player, player) &&
            _following &&
            episodeId == target) {
          _navigate(target);
        }
      });
      return;
    }
    unawaited(_sync());
  }

  void detach(PlaybackSession player) {
    if (!identical(_player, player)) return;
    _player = null;
    _episode = null;
    _sent = null;
  }

  void setFollowing({required bool enabled}) {
    _following = enabled;
    notifyListeners();
    if (enabled) openCurrent();
  }

  void openCurrent() {
    final id = episodeId;
    if (id == null) return;
    if (_episode != id) _navigate(id);
    unawaited(_sync());
  }

  Future<void> _sync() async {
    final session = _session;
    final state = _state;
    if (_syncing == _revision ||
        session == null ||
        state == null ||
        _disposed) {
      return;
    }
    final revision = _revision;
    _syncing = revision;
    try {
      final now = _now() + session.clockOffset;
      if (_hosting) {
        await _broadcast(session, state, now);
      } else if (_following && _episode == state.episodeId) {
        final player = _player;
        if (player != null) await _follow(player, state, now);
      }
    } on Exception catch (error) {
      if (_session == session && !_disposed) {
        if (error == PartyFailure.missing || error == PartyFailure.denied) {
          unawaited(leave(reason: failureText(error)));
        } else if (_notice == null) {
          _notice = 'Не удалось синхронизировать плеер';
          notifyListeners();
        }
      }
    } finally {
      if (_syncing == revision) _syncing = null;
    }
  }

  Future<void> _broadcast(
    PartySession session,
    PartyState current,
    int now,
  ) async {
    final value = _player?.value;
    final phase = switch (value) {
      null => PartyPhase.browsing,
      _ when !value.isInitialized => PartyPhase.starting,
      _ when value.isPlaying && !value.isBuffering => PartyPhase.playing,
      _ => PartyPhase.paused,
    };
    final position = value?.position ?? current.positionAt(now, Duration.zero);
    final rate = value?.playbackSpeed ?? current.rate;
    final id = _episode ?? current.episodeId;
    final last = _sent;
    if (last != null &&
        last.episodeId == id &&
        last.phase == phase &&
        last.rate == rate &&
        now - last.atMillis < 15000 &&
        (position - last.positionAt(now, Duration.zero)).abs() <
            const Duration(milliseconds: 500)) {
      return;
    }
    final next = PartyState(
      sequence: current.sequence + 1,
      atMillis: now,
      episodeId: id,
      position: position,
      rate: rate,
      phase: phase,
    );
    await session.connection.publish(next);
    if (_session != session || _disposed) return;
    _sent = next;
    _state = next;
    if (_notice != null || current.episodeId != id) {
      _notice = null;
      notifyListeners();
    }
  }

  Future<void> _follow(
    PlaybackSession player,
    PartyState state,
    int now,
  ) async {
    final value = player.value;
    if (!value.isInitialized || value.isBuffering) return;
    final target = state.positionAt(now, value.duration);
    if (value.playbackSpeed != state.rate) {
      await player.setPlaybackSpeed(state.rate);
    }
    if (!_active(player, state)) return;
    if ((value.position - target).abs() > const Duration(milliseconds: 600)) {
      await player.seekTo(target);
    }
    if (!_active(player, state)) return;
    final playing = state.phase == PartyPhase.playing;
    if (playing && !value.isPlaying && !value.isCompleted) {
      await player.play();
    } else if (!playing && value.isPlaying) {
      await player.pause();
    }
    if (_active(player, state) && _notice != null) {
      _notice = null;
      notifyListeners();
    }
  }

  bool _active(PlaybackSession player, PartyState state) =>
      !_disposed &&
      _following &&
      identical(_state, state) &&
      identical(_player, player);

  void _lost(Object error, StackTrace stack) => _disconnected();

  void _disconnected() {
    if (!_disposed && _session != null) {
      unawaited(leave(reason: PartyFailure.disconnected.message));
    }
  }

  Future<void> leave({String? reason}) async {
    final revision = ++_revision;
    final session = _session;
    final host = _hosting;
    _timer?.cancel();
    _timer = null;
    _session = null;
    _hosting = false;
    _busy = false;
    _members = const {};
    _state = null;
    _sent = null;
    _notice = reason;
    final cancelled = _events?.cancel();
    _events = null;
    if (!_disposed) notifyListeners();
    await cancelled;
    try {
      await session?.connection.close(endRoom: host && reason == null);
    } on Exception {
      if (!_disposed && revision == _revision) {
        _notice = 'Не удалось подтвердить закрытие комнаты';
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(leave());
    super.dispose();
  }
}
