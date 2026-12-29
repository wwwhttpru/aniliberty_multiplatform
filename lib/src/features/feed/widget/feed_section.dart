import 'package:aniliberty_multiplatform/src/features/feed/domain/feed_loadable.dart';
import 'package:flutter/widgets.dart';
import 'package:yx_state/yx_state.dart';
import 'package:yx_state_flutter/yx_state_flutter.dart';

/// Shares only the loading status with the feed. Content stays typed and
/// can change even when the feed remains in the success state.
abstract class FeedSection<SectionState extends Object, Data extends Object>
    extends StatelessWidget
    implements FeedLoadable {
  const FeedSection({super.key});

  @protected
  StateReadable<SectionState> get source;

  @protected
  Data? dataOf(SectionState state);

  @protected
  bool hasError(SectionState state);

  @protected
  Widget buildContent(BuildContext context, Data data);

  @override
  FeedLoadState get state => _loadState(source.state);

  @override
  Stream<FeedLoadState> get stream => source.stream.map(_loadState).distinct();

  FeedLoadState _loadState(SectionState state) {
    if (hasError(state)) {
      return FeedLoadState.error;
    }

    // Both idle and in-flight sections keep the feed loading.
    return dataOf(state) == null
        ? FeedLoadState.progress
        : FeedLoadState.success;
  }

  @override
  Widget build(BuildContext context) => StateBuilder<SectionState>(
    stateReadable: source,
    builder: (context, state, _) {
      final data = dataOf(state);
      return data == null
          ? const SizedBox.shrink()
          : buildContent(context, data);
    },
  );
}
