import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/episode.dart';
import 'package:collection/collection.dart';

/// An absent episode represents an announced, unreleased installment.
typedef EpisodeRow = ({String number, AnimeReleaseEpisodeModel? episode});

/// Uses server order for published specials and preserves fractional numbers.
/// Only future installments are inferred from the announced total.
List<EpisodeRow> episodeRows({
  required List<AnimeReleaseEpisodeModel> episodes,
  required int? total,
  required String query,
  required bool newestFirst,
}) {
  final ordered = episodes.sortedBy<num>((episode) => episode.sortOrder);
  final last =
      episodes.map((episode) => episode.ordinal.floor()).maxOrNull ?? 0;
  final rows = <EpisodeRow>[
    for (final episode in ordered)
      (number: formatOrdinal(episode.ordinal), episode: episode),
    if (total != null)
      for (var index = last + 1; index <= total; index++)
        (number: index.toString(), episode: null),
  ];

  final term = query.trim().toLowerCase();
  final source = newestFirst ? rows.reversed : rows;
  if (term.isEmpty) return source.toList();

  return source.where((row) {
    final episode = row.episode;
    return [
      row.number,
      ?episode?.name,
      ?episode?.nameEnglish,
    ].any((value) => value.toLowerCase().contains(term));
  }).toList();
}

/// A restriction applies to every playback and distribution entry point.
String? releaseRestriction(AnimeReleaseModel release) {
  if (release.isBlockedByCopyrights) {
    return 'Доступ ограничен правообладателем';
  }
  if (release.isBlockedByGeo) return 'Релиз недоступен в вашем регионе';
  return null;
}
