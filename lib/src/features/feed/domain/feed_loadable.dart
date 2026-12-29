import 'package:yx_state/yx_state.dart';

/// Loading status shared by a section and the whole feed.
enum FeedLoadState { progress, success, error }

/// Exposes loading status independently of a section's content.
abstract interface class FeedLoadable implements StateReadable<FeedLoadState> {
  /// Starts an initial load or retries a failure.
  /// Active and successful loads are left untouched.
  void read();
}
