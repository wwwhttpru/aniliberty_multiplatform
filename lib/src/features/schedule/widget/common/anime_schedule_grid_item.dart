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
  Widget build(BuildContext context) => ReleasePosterCard(
    release: animeSchedule.release,
    episode: animeSchedule.publishedReleaseEpisode,
    child: _Description(schedule: animeSchedule),
  );
}

class _Description extends StatelessWidget {
  final AnimeScheduleModel schedule;

  const _Description({required this.schedule});

  @override
  Widget build(BuildContext context) {
    final release = schedule.release;
    final textTheme = Theme.of(context).textTheme;
    final secondary = textTheme.bodySmall?.copyWith(color: Colors.white);
    final emphasis = textTheme.labelLarge?.copyWith(color: Colors.white);
    return Column(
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
