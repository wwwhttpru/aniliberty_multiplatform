import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/feed/feed.dart';
import 'package:aniliberty_multiplatform/src/features/release/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/common/common.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/consumer/consumer.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/scope/scope.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/widget_model/widget_model.dart';
import 'package:flutter/widgets.dart';

class ReleasesLatestFeedList extends StatefulWidget {
  const ReleasesLatestFeedList({super.key});

  @override
  State<ReleasesLatestFeedList> createState() => _ReleasesLatestFeedListState();
}

class _ReleasesLatestFeedListState extends State<ReleasesLatestFeedList> {
  late final IReleasesLatestWM _releasesLatestWM;

  @override
  void initState() {
    super.initState();
    _releasesLatestWM = ReleasesScope.releasesLatestWMOf(
      context,
      listen: false,
    );

    _releasesLatestWM.read();
  }

  @override
  Widget build(BuildContext context) => FeedCategoryItem(
    title: 'Новые эпизоды',
    subtitle: 'Самые новые и свежие эпизоды в любимой озвучке',
    onTap: _releasesLatestWM.openAll,
    child: ReleasesLatestStateBuilder(
      builder: (context, state, _) => AnimateSwitchLayout(
        child: state.map<Widget>(
          idle: (_) => const ProgressLayout(),
          progress: (_) => const ProgressLayout(),
          success: (success) => _SuccessLayout(success.releases),
          error: (_) => ErrorLayout(onTap: _releasesLatestWM.read),
        ),
      ),
    ),
  );
}

class _SuccessLayout extends StatelessWidget {
  final AnimeReleasesModel animeReleases;

  const _SuccessLayout(this.animeReleases);

  @override
  Widget build(BuildContext context) {
    if (animeReleases.releases.isEmpty) {
      return const Center(child: Text('Новых эпизодов пока нет'));
    }

    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: context.spacingH,
      itemCount: animeReleases.releases.length,
      itemBuilder: (context, index) {
        final value = animeReleases.releases.elementAtOrNull(index);
        if (value == null) return null;
        return SizedBox(
          width: 180,
          child: ReleaseGridItem(key: ValueKey(value.id), animeRelease: value),
        );
      },
      separatorBuilder: (context, index) =>
          const SizedBox(width: FeedCategoryItem.hPadding),
    );
  }
}
