/// Personal lists supported by AniLiberty.
enum LibrarySection {
  favorites('Избранное'),
  collections('Коллекции'),
  notifications('Уведомления');

  final String label;
  const LibrarySection(this.label);
}

enum CollectionStatus {
  planned('Запланировано'),
  watching('Смотрю'),
  watched('Просмотрено'),
  postponed('Отложено'),
  abandoned('Брошено');

  final String label;
  const CollectionStatus(this.label);
}

enum LibraryFilter {
  genres('Жанры'),
  years('Годы'),
  types('Типы'),
  ageRatings('Возраст'),
  sorting('Сортировка');

  final String label;
  const LibraryFilter(this.label);
}

typedef LibraryFilters = Map<LibraryFilter, Set<String>>;
typedef FilterOptions = Map<LibraryFilter, Map<String, String>>;

typedef LibraryEpisode = ({String id, double ordinal, Duration duration});

final class LibraryItem {
  final int id;
  final String? alias;
  final String title;
  final int? year;
  final String? poster;
  final String? format;
  final String? ageRating;
  final List<String> genres;
  final List<LibraryEpisode> episodes;
  final int? episodesTotal;
  final bool isOngoing;

  const LibraryItem({
    required this.id,
    required this.title,
    this.alias,
    this.year,
    this.poster,
    this.format,
    this.ageRating,
    this.genres = const [],
    this.episodes = const [],
    this.episodesTotal,
    this.isOngoing = false,
  });
}

typedef LibraryPage = ({List<LibraryItem> items, int pages, int total});
typedef PushDevice = ({
  String? browser,
  String? platform,
  bool standalone,
  bool active,
  DateTime createdAt,
});

typedef NotificationSettings = ({
  bool available,
  bool all,
  bool favorites,
  Set<CollectionStatus> collections,
});

/// Scoped to the signed-in user. Setting a null score or status removes it.
abstract interface class ILibraryRepository {
  Future<LibraryPage> load(
    LibrarySection section, {
    required int page,
    CollectionStatus? status,
    String search = '',
    LibraryFilters filters = const {},
  });
  Future<FilterOptions> options(LibrarySection section);
  Future<Set<int>> favorites();
  Future<Map<int, CollectionStatus>> collections();
  Future<Set<int>> subscriptions();
  Future<int?> score(int releaseId);
  Future<void> setFavorite(int releaseId, {required bool enabled});
  Future<void> setCollection(int releaseId, CollectionStatus? status);
  Future<void> setScore(int releaseId, int? score);
  Future<void> setSubscription(int releaseId, {required bool enabled});
  Future<List<PushDevice>> devices();
  Future<NotificationSettings> notifications();
  Future<NotificationSettings> changeNotifications({
    required bool enabled,
    CollectionStatus? collection,
    bool favorites = false,
  });
}

/// The API only accepts push preferences from its own website.
final class NotificationOriginRequired implements Exception {
  final Object cause;
  const NotificationOriginRequired(this.cause);
}
