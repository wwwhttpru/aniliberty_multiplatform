import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/feed/widget/home_shortcuts.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/franchises.dart';
import 'package:aniliberty_multiplatform/src/features/genres/genres.dart';
import 'package:aniliberty_multiplatform/src/features/promotions/promotions.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/schedule.dart';
import 'package:aniliberty_multiplatform/src/features/settings/settings.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/widget/torrent_list.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/video_content.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_state_flutter/yx_state_flutter.dart';

class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: CustomScrollView(
      slivers: [
        const SliverAppBar(
          title: Text('Главная'),
          pinned: true,
          actions: [HomeShortcuts()],
        ),
        StateBuilder<SettingValueState<bool?>>(
          stateReadable: SettingsScope.containerOf(context).promotionsSM,
          builder: (context, state, _) {
            if (!(state.value ?? !context.windowSize.isCompactWidth)) {
              return const SliverToBoxAdapter();
            }
            return SliverPadding(
              padding: context.spacingAll.copyWith(bottom: 24),
              sliver: const SliverToBoxAdapter(child: PromotionsBannerLayout()),
            );
          },
        ),
        const SliverToBoxAdapter(child: ReleasesLatestFeedList()),
        const SliverToBoxAdapter(child: ScheduleNowFeedList()),
        const SliverToBoxAdapter(child: VideoContentRandomFeedList()),
        const SliverToBoxAdapter(child: FranchisesRandomFeedList()),
        const SliverToBoxAdapter(child: GenresRandomFeedList()),
        SliverPadding(
          padding: context.spacingAll.copyWith(top: 0),
          sliver: const TorrentListSliver(preview: true),
        ),
      ],
    ),
  );
}
