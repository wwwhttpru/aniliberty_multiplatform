import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/feed/domain/feed_loadable.dart';
import 'package:aniliberty_multiplatform/src/features/feed/domain/feed_loader.dart';
import 'package:aniliberty_multiplatform/src/features/feed/widget/feed_section.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/franchises.dart';
import 'package:aniliberty_multiplatform/src/features/genres/genres.dart';
import 'package:aniliberty_multiplatform/src/features/promotions/promotions.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/schedule.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/video_content.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_state_flutter/yx_state_flutter.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  late final _sections = <FeedSection<Object, Object>>[
    PromotionsFeedSection(PromotionsScope.containerOf(context, listen: false)),
    ReleasesLatestFeedList(ReleasesScope.containerOf(context, listen: false)),
    ScheduleNowFeedList(ScheduleScope.containerOf(context, listen: false)),
    VideoContentRandomFeedList(
      VideoContentScope.containerOf(context, listen: false),
    ),
    FranchisesRandomFeedList(
      FranchisesScope.containerOf(context, listen: false),
    ),
    GenresRandomFeedList(GenresScope.containerOf(context, listen: false)),
  ];
  late final _loader = FeedLoader(_sections);

  @override
  void initState() {
    super.initState();
    _loader.read();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: CustomScrollView(
      slivers: [
        const SliverAppBar(title: Text('Главная'), pinned: true),
        StateBuilder<FeedLoadState>(
          stateReadable: _loader,
          builder: (context, state, _) => switch (state) {
            FeedLoadState.progress => const SliverFillRemaining(
              hasScrollBody: false,
              child: ProgressLayout(),
            ),
            FeedLoadState.error => SliverFillRemaining(
              hasScrollBody: false,
              child: ErrorLayout(onTap: _loader.read),
            ),
            FeedLoadState.success => SliverMainAxisGroup(
              slivers: [
                for (final section in _sections)
                  SliverToBoxAdapter(child: section),
              ],
            ),
          },
        ),
      ],
    ),
  );
}
