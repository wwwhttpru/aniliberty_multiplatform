import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/release/episode_list.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/scope/releases_scope.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/episode.dart';
import 'package:material_ui/material_ui.dart';

class ReleaseGridItem extends StatelessWidget {
  final AnimeReleaseModel animeRelease;

  const ReleaseGridItem({required this.animeRelease, super.key});

  @override
  Widget build(BuildContext context) => ReleasePosterCard(
    release: animeRelease,
    episode: animeRelease.latestEpisode,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(
          animeRelease.name.main,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(color: Colors.white),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        Text(
          _subtitle,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Colors.white),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    ),
  );

  String get _subtitle {
    final episode = animeRelease.latestEpisode;
    if (episode == null) return animeRelease.yearSeasonTypeAgeLabel;
    final total = animeRelease.episodesTotal;
    final label = 'Эпизод ${formatOrdinal(episode.ordinal)}';
    return total == null ? label : '$label из $total';
  }
}

/// The poster opens the release. A separate button plays the specified episode,
/// which may differ from the latest one on a schedule card.
class ReleasePosterCard extends StatelessWidget {
  final AnimeReleaseModel release;
  final AnimeReleaseEpisodeModel? episode;
  final Widget child;

  const ReleasePosterCard({
    required this.release,
    required this.episode,
    required this.child,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final poster = release.poster.optimized;
    return ClipRRect(
      borderRadius: context.resolver.cardBorderRadius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          StorageNetworkImage(src: poster.src, thumbnail: poster.thumbnail),
          PositionedDirectional(
            top: 6,
            start: 6,
            end: 56,
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _RatingBadge(score: release.rating?.average),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 38),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Color(0xC9000000),
                      Color(0xF2000000),
                    ],
                    stops: [0, 0.26, 1],
                  ),
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 38, 10, 10),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.bottomStart,
                      child: SizedBox(width: 158, child: child),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: Tooltip(
              message: [
                release.name.main,
                release.yearSeasonTypeAgeLabel,
                release.genresLabel,
              ].where((text) => text.isNotEmpty).join('\n'),
              child: InkWell(onTap: () => _openRelease(context)),
            ),
          ),
          if (episode case final selected?
              when releaseRestriction(release) == null)
            PositionedDirectional(
              top: 4,
              end: 4,
              child: IconButton.filled(
                tooltip: 'Смотреть эпизод ${formatOrdinal(selected.ordinal)}',
                onPressed: () => _play(context, selected.id),
                icon: const Icon(Icons.play_arrow),
              ),
            ),
        ],
      ),
    );
  }

  void _openRelease(BuildContext context) =>
      ReleasesScope.navigationInteractorOf(
        context,
        listen: false,
      ).openRelease(release.alias);

  void _play(BuildContext context, String episodeId) =>
      ReleasesScope.navigationInteractorOf(
        context,
        listen: false,
      ).openEpisode(episodeId);
}

class _RatingBadge extends StatelessWidget {
  final double? score;
  const _RatingBadge({required this.score});

  @override
  Widget build(BuildContext context) {
    final rating = score;
    if (rating == null) return const SizedBox.shrink();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Text(
          '★ ${rating.toStringAsFixed(1)}',
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(color: Colors.white),
        ),
      ),
    );
  }
}
