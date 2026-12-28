import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/episode.dart';
import 'package:material_ui/material_ui.dart';

/// Shows release information without requiring a mouse. The play action opens
/// the published episode while tapping the poster opens the full release.
class AnimeScheduleGridItem extends StatelessWidget {
  final AnimeScheduleModel animeSchedule;

  const AnimeScheduleGridItem({required this.animeSchedule, super.key});

  @override
  Widget build(BuildContext context) {
    final release = animeSchedule.release;
    final poster = release.poster.optimized;
    final episode = animeSchedule.publishedReleaseEpisode;
    final canPlay = !release.isBlockedByGeo && !release.isBlockedByCopyrights;
    return ClipRRect(
      borderRadius: context.resolver.cardBorderRadius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          StorageNetworkImage(src: poster.src, thumbnail: poster.thumbnail),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black54,
                  Colors.transparent,
                  Colors.black87,
                  Colors.black,
                ],
                stops: [0, 0.22, 0.7, 1],
              ),
            ),
          ),
          _Description(schedule: animeSchedule),
          Material(
            type: MaterialType.transparency,
            child: InkWell(onTap: () => _openRelease(context)),
          ),
          if (episode != null && canPlay)
            PositionedDirectional(
              top: 4,
              end: 4,
              child: IconButton.filled(
                tooltip: 'Смотреть эпизод ${formatOrdinal(episode.ordinal)}',
                onPressed: () => _openEpisode(context, episode.id),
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
      ).openRelease(animeSchedule.release.alias);

  void _openEpisode(BuildContext context, String id) =>
      ReleasesScope.navigationInteractorOf(
        context,
        listen: false,
      ).openEpisode(id);
}

class _Description extends StatelessWidget {
  final AnimeScheduleModel schedule;

  const _Description({required this.schedule});

  @override
  Widget build(BuildContext context) {
    final release = schedule.release;
    final textTheme = Theme.of(context).textTheme;
    final secondary = textTheme.bodySmall?.copyWith(color: Colors.white70);
    final emphasis = textTheme.labelLarge?.copyWith(color: Colors.white);
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (release.rating?.average case final rating?)
            Text('★ ${rating.toStringAsFixed(1)}', style: emphasis),
          const Spacer(),
          Flexible(
            flex: 4,
            child: Align(
              alignment: Alignment.bottomLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomLeft,
                child: SizedBox(
                  width: 155,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 3,
                    children: [
                      if (release.notification case final notice?
                          when notice.trim().isNotEmpty)
                        Text(
                          notice,
                          style: secondary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      if (schedule.statusLabel case final status?)
                        Text(
                          status,
                          style: emphasis,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      Text(
                        release.name.main,
                        style: textTheme.titleSmall?.copyWith(
                          color: Colors.white,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        release.yearSeasonTypeAgeLabel,
                        style: secondary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (release.genresLabel.isNotEmpty)
                        Text(
                          release.genresLabel,
                          style: secondary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A published episode takes precedence over the next expected episode.
extension ScheduleStatus on AnimeScheduleModel {
  String? get statusLabel {
    if (fullSeasonIsReleased) return 'Полный сезон';
    final total = release.episodesTotal;
    final suffix = total == null ? '' : ' из $total';
    final episode = publishedReleaseEpisode;
    if (episode != null) {
      return 'Эпизод ${formatOrdinal(episode.ordinal)}$suffix';
    }
    final next = nextReleaseEpisodeNumber;
    if (next == null) return null;
    return 'Ждём $next-й$suffix';
  }
}
