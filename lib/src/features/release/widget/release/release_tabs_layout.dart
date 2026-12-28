import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/release/episode_list.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/release/release_episodes_layout.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/release/release_members_layout.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/release/release_related_layout.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/widget/torrent_list.dart';
import 'package:material_ui/material_ui.dart';

class ReleaseTabsLayout extends StatelessWidget {
  const ReleaseTabsLayout({super.key});

  @override
  Widget build(BuildContext context) => TabBar(
    isScrollable: true,
    tabAlignment: TabAlignment.start,
    padding: EdgeInsets.zero,
    splashBorderRadius: context.resolver.splashBorderRadius,
    labelPadding: const EdgeInsets.symmetric(horizontal: 12),
    indicatorSize: TabBarIndicatorSize.tab,
    dividerHeight: 0,
    tabs: const [
      Tab(text: 'Эпизоды'),
      Tab(text: 'Связанное'),
      Tab(text: 'Работа над релизом'),
      Tab(text: 'Торренты'),
    ],
  );
}

class ReleaseTabsBodyLayout extends StatelessWidget {
  final AnimeReleaseModel animeRelease;

  const ReleaseTabsBodyLayout({required this.animeRelease, super.key});

  @override
  Widget build(BuildContext context) {
    final controller = DefaultTabController.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, child) {
        final index = controller.index;

        switch (index) {
          case 0:
            return ReleaseEpisodesLayout(releaseModel: animeRelease);
          case 1:
            return ReleaseRelatedLayout(
              key: ValueKey(animeRelease.id),
              releaseId: animeRelease.id,
            );
          case 2:
            return ReleaseMembersLayout(releaseModel: animeRelease);
          case 3:
            final restriction = releaseRestriction(animeRelease);
            if (restriction != null) {
              return SliverToBoxAdapter(child: Text(restriction));
            }
            return TorrentListSliver(
              key: ValueKey(animeRelease.id),
              releaseId: animeRelease.id,
            );
        }

        return const SliverToBoxAdapter(child: SizedBox.shrink());
      },
    );
  }
}
