import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/release/episode_list.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/scope/releases_scope.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/episode.dart';
import 'package:material_ui/material_ui.dart';

/// The poster opens the release. A separate button plays its latest episode.
class ReleaseGridItem extends StatelessWidget {
  final AnimeReleaseModel animeRelease;

  const ReleaseGridItem({required this.animeRelease, super.key});

  @override
  Widget build(BuildContext context) {
    final episode = animeRelease.latestEpisode;
    final score = animeRelease.rating?.average;
    final restriction = releaseRestriction(animeRelease);
    final title = animeRelease.name.main;

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Stack(
        fit: StackFit.expand,
        children: [
          StorageNetworkImage(
            src: animeRelease.poster.optimized.src,
            thumbnail: animeRelease.poster.optimized.thumbnail,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black87],
                stops: [0.35, 1],
              ),
            ),
          ),
          if (score != null)
            Positioned(
              left: 6,
              top: 6,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  child: Text(
                    score.toStringAsFixed(1),
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomLeft,
                child: SizedBox(
                  width: 165,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Colors.white,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        _subtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.white,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Material(
            color: Colors.transparent,
            child: Tooltip(
              message: [
                title,
                animeRelease.yearSeasonTypeAgeLabel,
                animeRelease.genresLabel,
              ].where((text) => text.isNotEmpty).join('\n'),
              child: InkWell(onTap: () => _openRelease(context)),
            ),
          ),
          if (episode != null && restriction == null)
            Positioned(
              top: 4,
              right: 4,
              child: IconButton.filled(
                tooltip: 'Смотреть эпизод ${formatOrdinal(episode.ordinal)}',
                onPressed: () => _play(context, episode.id),
                icon: const Icon(Icons.play_arrow),
              ),
            ),
        ],
      ),
    );
  }

  String get _subtitle {
    final episode = animeRelease.latestEpisode;
    if (episode == null) return animeRelease.yearSeasonTypeAgeLabel;
    final total = animeRelease.episodesTotal;
    final label = 'Эпизод ${formatOrdinal(episode.ordinal)}';
    return total == null ? label : '$label из $total';
  }

  void _openRelease(BuildContext context) =>
      ReleasesScope.navigationInteractorOf(
        context,
        listen: false,
      ).openRelease(animeRelease.alias);

  void _play(BuildContext context, String episodeId) =>
      ReleasesScope.navigationInteractorOf(
        context,
        listen: false,
      ).openEpisode(episodeId);
}
