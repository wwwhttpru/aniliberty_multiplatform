import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/feed/di/di.dart';
import 'package:aniliberty_multiplatform/src/features/feed/domain/feed_loadable.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_state_flutter/yx_state_flutter.dart';

class FeedScreen extends StatefulWidget {
  final FeedContainerOutputScope scope;

  const FeedScreen({required this.scope, super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  @override
  void initState() {
    super.initState();
    widget.scope.loader.read();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: CustomScrollView(
      slivers: [
        const SliverAppBar(title: Text('Главная'), pinned: true),
        StateBuilder<FeedLoadState>(
          stateReadable: widget.scope.loader,
          builder: (context, state, _) => switch (state) {
            FeedLoadState.progress => const SliverFillRemaining(
              hasScrollBody: false,
              child: ProgressLayout(),
            ),
            FeedLoadState.error => SliverFillRemaining(
              hasScrollBody: false,
              child: ErrorLayout(onTap: widget.scope.loader.read),
            ),
            FeedLoadState.success => SliverMainAxisGroup(
              slivers: [
                for (final section in widget.scope.sections)
                  SliverToBoxAdapter(child: section),
              ],
            ),
          },
        ),
      ],
    ),
  );
}
