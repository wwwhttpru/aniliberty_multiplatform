import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/feed/domain/feed_loadable.dart';
import 'package:rxdart/rxdart.dart';

/// Waits for every section to finish before reporting a failure.
class FeedLoader implements FeedLoadable {
  final List<FeedLoadable> _sections;
  final _state = BehaviorSubject<FeedLoadState>.seeded(FeedLoadState.progress);
  late final StreamSubscription<FeedLoadState> _subscription;

  FeedLoader(this._sections);

  @override
  FeedLoadState get state => _state.value;

  @override
  Stream<FeedLoadState> get stream => _state.stream.skip(1);

  Future<void> init() async {
    _subscription = Rx.merge(
      _sections.map((section) => section.stream),
    ).listen((_) => _updateState());
    _updateState();
  }

  Future<void> dispose() async {
    await _subscription.cancel();
    await _state.close();
  }

  @override
  void read() {
    for (final section in _sections) {
      if (section.state != FeedLoadState.success) {
        section.read();
      }
    }
  }

  void _updateState() {
    final next = _resolveState();
    if (next != state) {
      _state.add(next);
    }
  }

  FeedLoadState _resolveState() {
    if (_sections.any((section) => section.state == FeedLoadState.progress)) {
      return FeedLoadState.progress;
    }

    if (_sections.any((section) => section.state == FeedLoadState.error)) {
      return FeedLoadState.error;
    }

    return FeedLoadState.success;
  }
}
