import 'dart:async';

import 'package:aniliberty_multiplatform/src/common/widget/open_external_link.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:material_ui/material_ui.dart';

/// Public ratings and counts. Personal choices are managed separately.
class ReleaseStatistics extends StatelessWidget {
  final AnimeReleaseModel release;

  const ReleaseStatistics({required this.release, super.key});

  @override
  Widget build(BuildContext context) {
    final rating = release.rating;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (rating != null)
              ActionChip(
                avatar: const Icon(Icons.star),
                label: Text(
                  '${rating.average?.toStringAsFixed(1) ?? '—'} · ${rating.votes}',
                ),
                tooltip: 'Оценки AniLiberty',
                onPressed: () => _showStatistics(context),
              ),
            if (release.shikimori case final source?)
              _ExternalScore(name: 'Шикимори', score: source),
            if (release.mal case final source?)
              _ExternalScore(name: 'MAL', score: source),
            TextButton.icon(
              onPressed: () => _showStatistics(context),
              icon: const Icon(Icons.bar_chart),
              label: const Text('Статистика'),
            ),
          ],
        ),
      ],
    );
  }

  void _showStatistics(BuildContext context) {
    unawaited(
      showDialog<void>(
        context: context,
        builder: (context) => _StatisticsDialog(release),
      ),
    );
  }
}

class _ExternalScore extends StatelessWidget {
  final String name;
  final ExternalReleaseRating score;

  const _ExternalScore({required this.name, required this.score});

  @override
  Widget build(BuildContext context) {
    final rating = score.rating;
    if (rating == null) return const SizedBox.shrink();
    final link = score.url;
    final uri = link == null ? null : Uri.tryParse(link);
    final votes = score.votes;
    return TextButton(
      onPressed: uri == null ? null : () => _open(context, uri),
      child: Text(
        [
          '$name ${rating.toStringAsFixed(2)}',
          if (votes != null) votes.toString(),
        ].join(' · '),
      ),
    );
  }

  void _open(BuildContext context, Uri uri) =>
      unawaited(openExternalLink(context, uri));
}

class _StatisticsDialog extends StatelessWidget {
  final AnimeReleaseModel release;

  const _StatisticsDialog(this.release);

  @override
  Widget build(BuildContext context) {
    final rating = release.rating;
    final counts = {
      'В избранном': release.addedInUsersFavorites,
      'Запланировано': release.plannedCount,
      'Смотрю': release.watchingCount,
      'Просмотрено': release.watchedCount,
      'Отложено': release.postponedCount,
      'Брошено': release.abandonedCount,
    };

    return AlertDialog(
      title: const Text('Статистика'),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          for (final entry in counts.entries)
            if (entry.value case final count?) Text('${entry.key}: $count'),
          if (rating != null) ...[
            const Divider(),
            Text('Оценки AniLiberty · ${rating.votes}'),
            if (rating.distribution case final distribution?)
              for (var score = 10; score >= 1; score--)
                if (distribution[score.toString()] case final count?)
                  _RatingRow(score: score, count: count, votes: rating.votes),
          ],
        ],
      ),
      actions: const [CloseButton()],
    );
  }
}

class _RatingRow extends StatelessWidget {
  final int score;
  final int count;
  final int votes;

  const _RatingRow({
    required this.score,
    required this.count,
    required this.votes,
  });

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      SizedBox(width: 24, child: Text(score.toString())),
      Expanded(
        child: LinearProgressIndicator(value: votes == 0 ? 0 : count / votes),
      ),
      Text(count.toString()),
    ],
  );
}
