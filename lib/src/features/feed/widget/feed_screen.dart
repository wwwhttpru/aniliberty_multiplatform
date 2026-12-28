import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/franchises.dart';
import 'package:aniliberty_multiplatform/src/features/genres/genres.dart';
import 'package:aniliberty_multiplatform/src/features/promotions/promotions.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:aniliberty_multiplatform/src/features/schedule/schedule.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/video_content.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rxdart/rxdart.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  late final _promotions = PromotionsScope.containerOf(context, listen: false);
  late final _releases = ReleasesScope.containerOf(context, listen: false);
  late final _schedule = ScheduleScope.containerOf(context, listen: false);
  late final _videos = VideoContentScope.containerOf(context, listen: false);
  late final _franchises = FranchisesScope.containerOf(context, listen: false);
  late final _genres = GenresScope.containerOf(context, listen: false);
  late final Stream<Object> _changes;

  @override
  void initState() {
    super.initState();
    _changes = Rx.merge<Object>([
      _promotions.promotionsSM.stream,
      _releases.releasesLatestSM.stream,
      _schedule.scheduleNowSM.stream,
      _videos.videoContentRandomSM.stream,
      _franchises.franchisesRandomSM.stream,
      _genres.genresRandomSM.stream,
    ]);
    _read();
  }

  void _read() {
    _promotions.promotionsWM.read();
    _releases.releasesLatestWM.read();
    _schedule.scheduleNowWM.read();
    _videos.videoContentRandomWM.read();
    _franchises.franchisesRandomWM.read();
    _genres.genresRandomWM.read();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: CustomScrollView(
      slivers: [
        const SliverAppBar(title: Text('Главная'), pinned: true),
        StreamBuilder<Object>(stream: _changes, builder: _buildFeed),
      ],
    ),
  );

  Widget _buildFeed(BuildContext context, AsyncSnapshot<Object> _) {
    final promotionsState = _promotions.promotionsSM.state;
    final releasesState = _releases.releasesLatestSM.state;
    final scheduleState = _schedule.scheduleNowSM.state;
    final videosState = _videos.videoContentRandomSM.state;
    final franchisesState = _franchises.franchisesRandomSM.state;
    final genresState = _genres.genresRandomSM.state;

    if (promotionsState.isIdle ||
        promotionsState.isProgress ||
        releasesState.isIdle ||
        releasesState.isProgress ||
        scheduleState.isIdle ||
        scheduleState.isProgress ||
        videosState.isIdle ||
        videosState.isProgress ||
        franchisesState.isIdle ||
        franchisesState.isProgress ||
        genresState.isIdle ||
        genresState.isProgress) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: ProgressLayout(),
      );
    }

    final promotions = promotionsState.mapOrNull(
      success: (value) => value.mediaPromotions,
    );
    final releases = releasesState.mapOrNull(
      success: (value) => value.releases,
    );
    final schedule = scheduleState.mapOrNull(
      success: (value) => value.animeScheduleNow,
    );
    final videos = videosState.mapOrNull(
      success: (value) => value.mediaVideoContents,
    );
    final franchises = franchisesState.mapOrNull(
      success: (value) => value.animeFranchises,
    );
    final genres = genresState.mapOrNull(success: (value) => value.animeGenres);
    if (promotions == null ||
        releases == null ||
        schedule == null ||
        videos == null ||
        franchises == null ||
        genres == null) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: ErrorLayout(onTap: _read),
      );
    }

    return SliverMainAxisGroup(
      slivers: [
        if (promotions.promotions.isNotEmpty)
          SliverPadding(
            padding: context.spacingAll.copyWith(bottom: 24),
            sliver: SliverToBoxAdapter(
              child: SizedBox(
                height: 320,
                child: PromotionsBannerLayout(promotions),
              ),
            ),
          ),
        SliverToBoxAdapter(child: ReleasesLatestFeedList(releases)),
        SliverToBoxAdapter(child: ScheduleNowFeedList(schedule)),
        SliverToBoxAdapter(child: VideoContentRandomFeedList(videos)),
        SliverToBoxAdapter(child: FranchisesRandomFeedList(franchises)),
        SliverToBoxAdapter(child: GenresRandomFeedList(genres)),
      ],
    );
  }
}
