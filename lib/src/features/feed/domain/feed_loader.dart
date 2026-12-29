import 'package:aniliberty_multiplatform/src/features/feed/domain/feed_loadable.dart';
import 'package:rxdart/rxdart.dart';

/// Waits for every section to finish before reporting a failure.
class FeedLoader implements FeedLoadable {
  final List<FeedLoadable> _sections;

  const FeedLoader(this._sections);

  @override
  FeedLoadState get state {
    if (_sections.any((section) => section.state == FeedLoadState.progress)) {
      return FeedLoadState.progress;
    }

    if (_sections.any((section) => section.state == FeedLoadState.error)) {
      return FeedLoadState.error;
    }

    return FeedLoadState.success;
  }

  @override
  Stream<FeedLoadState> get stream => Rx.merge(
    _sections.map((section) => section.stream),
  ).map((_) => state).distinct().share();

  @override
  void read() {
    for (final section in _sections) {
      section.read();
    }
  }
}
