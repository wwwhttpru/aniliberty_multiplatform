/// Binds progress to the session that opened an episode.
abstract interface class IPlaybackHistoryFactory {
  IPlaybackHistory create();
}

/// Persists the last playback position in the current session.
abstract interface class IPlaybackHistory {
  /// Returns null for a new or completed episode.
  Future<Duration?> resumePosition(String episodeId);

  /// Writes a checkpoint. Stale sessions must never update another account.
  Future<void> record({
    required String episodeId,
    required String releaseAlias,
    required String releaseName,
    required double ordinal,
    required Duration position,
    required Duration duration,
    required bool completed,
  });
}

/// Snapshot used by the history list and episode actions.
final class PlaybackEntry {
  /// Only account history rows have an ID distinct from the episode ID.
  final int? historyId;
  final String episodeId;
  final String releaseAlias;
  final String releaseName;
  final double ordinal;
  final Duration position;
  final Duration duration;
  final bool completed;
  final DateTime updatedAt;

  const PlaybackEntry({
    required this.episodeId,
    required this.releaseAlias,
    required this.releaseName,
    required this.ordinal,
    required this.position,
    required this.duration,
    required this.completed,
    required this.updatedAt,
    this.historyId,
  });

  String get number => ordinal.toString().replaceFirst(RegExp(r'\.0$'), '');
}

/// Calendar filters use UTC days to match the server.
enum HistoryPeriod {
  today('Сегодня', 1),
  yesterday('Вчера', 2),
  week('Неделя', 7),
  month('Месяц', 30);

  final String label;
  final int days;
  const HistoryPeriod(this.label, this.days);

  bool includes(DateTime timestamp, DateTime now) {
    final utc = now.toUtc();
    final midnight = DateTime.utc(utc.year, utc.month, utc.day);
    final day = timestamp.toUtc();
    if (this == yesterday && !day.isBefore(midnight)) return false;
    return !day.isBefore(midnight.subtract(Duration(days: days - 1)));
  }
}

/// Counts describe the result of switching one filter while keeping the other.
/// A missing count means the server did not supply it.
typedef HistoryPage = ({
  List<PlaybackEntry> entries,
  bool hasNext,
  Map<String, int> counts,
});
typedef EpisodeProgress = ({Duration position, bool completed});

/// Allows the player, episode list and history to share the same session.
abstract interface class HistorySession implements IPlaybackHistory {
  /// At most one unfinished episode per release, in viewing order.
  Future<List<PlaybackEntry>> continueWatching();

  Future<HistoryPage> load({
    required int page,
    HistoryPeriod? period,
    bool? watched,
  });

  /// Completed episodes across releases, fetched in one timecodes request.
  Future<Set<String>> watchedEpisodeIds();
  Future<Map<String, EpisodeProgress>> progress(String alias);
  Future<void> removeEntry(PlaybackEntry entry);
  Future<void> remove(Iterable<String> episodeIds);
  Future<void> save(Iterable<PlaybackEntry> entries);
}

abstract interface class HistoryFactory implements IPlaybackHistoryFactory {
  @override
  HistorySession create();
}
