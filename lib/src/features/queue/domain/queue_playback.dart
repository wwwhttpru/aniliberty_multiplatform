import 'package:aniliberty_multiplatform/src/features/queue/domain/episode_queue.dart';

/// A queue route is independent from the episode order within a release.
/// Retain the successor when a completed item disappears and autoplay is off.
final class QueuePlayback {
  final EpisodeQueue queue;
  final String activeId;
  final void Function(String) select;
  final void Function() _onEnd;
  String? _successor;
  bool _watched = false;
  bool _finished = false;
  bool _navigating = false;
  bool _active = true;

  QueuePlayback({
    required this.queue,
    required this.activeId,
    required this.select,
    required this._onEnd,
  });

  String? get nextId {
    final index = queue.items.indexWhere((item) => item.id == activeId);
    if (index >= 0) return queue.items.elementAtOrNull(index + 1)?.id;
    // A shared queue URL can point to an episode outside this device's list.
    if (!_watched) return queue.items.firstOrNull?.id;
    final remembered = _successor;
    if (remembered != null && queue.contains(remembered)) return remembered;
    return null;
  }

  /// As on the site, watching 85% consumes the item but playback continues
  /// through the credits until the actual end event.
  void markWatched() {
    if (!_active || _watched) return;
    _successor = nextId;
    _watched = true;
    queue.remove(activeId);
  }

  void skipMissing() {
    if (queue.contains(activeId)) finish(autoAdvance: true);
  }

  void finish({required bool autoAdvance}) {
    if (!_active || _finished) return;
    _finished = true;
    markWatched();
    if (!autoAdvance) return;
    if (nextId == null) {
      _onEnd();
    } else {
      playNext();
    }
  }

  void playNext() {
    final next = nextId;
    if (!_active || next == null || _navigating) return;
    _navigating = true;
    select(next);
  }

  /// Never reopen the player on a late 404 or completion after leaving it.
  void deactivate() => _active = false;
}
