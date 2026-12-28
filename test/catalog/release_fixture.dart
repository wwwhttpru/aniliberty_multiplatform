import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';

/// Builds a minimal release for discovery and schedule scenarios.
AnimeReleaseModel discoveryRelease(
  int id, {
  int day = 1,
  AnimeReleaseNameModel name = const AnimeReleaseNameModel(main: 'Forest'),
}) => AnimeReleaseModel(
  id: id,
  name: name,
  alias: 'release-$id',
  year: 2025,
  type: const AnimeReleaseTypeModel(),
  season: const AnimeReleaseSeasonModel(),
  poster: const PosterPreviewModel(optimized: PosterPreviewOptimizedModel()),
  updatedAt: DateTime.utc(2025, 1, id),
  episodesTotal: 12,
  isOngoing: true,
  ageRating: const AnimeReleaseAgeRatingModel(
    value: 'R12_PLUS',
    label: '12+',
    isAdult: false,
    description: '12+',
  ),
  publishDay: AnimeReleasePublishDayModel(
    value: day,
    description: 'day-$day',
  ),
  isInProduction: true,
  isBlockedByGeo: false,
  isBlockedByCopyrights: false,
  addedInUsersFavorites: 0,
);
