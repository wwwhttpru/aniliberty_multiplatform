import 'package:aniliberty_multiplatform/src/features/torrents/domain/torrent.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/domain/torrent_repository.dart';
import 'package:yx_state/yx_state.dart';

/// A failed request retains the items and page number for retry.
enum TorrentStatus { loading, loaded, error }

/// Immutable snapshot of the loaded pages. A null next page marks the end.
final class TorrentState {
  final TorrentStatus status;
  final List<Torrent> items;
  final int? nextPage;
  final int firstPage;
  final bool requestingPrevious;

  const TorrentState._({
    required this.status,
    required this.firstPage,
    required this.nextPage,
    this.items = const [],
    this.requestingPrevious = false,
  });

  TorrentState _withStatus(TorrentStatus status, {required bool previous}) =>
      TorrentState._(
        status: status,
        items: items,
        firstPage: firstPage,
        nextPage: nextPage,
        requestingPrevious: previous,
      );

  TorrentState _merge(TorrentList page, {required bool previous}) {
    final pagination = page.meta?.pagination;
    final hasMore = pagination != null && !pagination.isEndOfPage;
    final byId = {
      if (!previous)
        for (final item in items) item.id: item,
      for (final item in page.data) item.id: item,
      if (previous)
        for (final item in items) item.id: item,
    };

    return TorrentState._(
      status: TorrentStatus.loaded,
      items: List.unmodifiable(byId.values),
      firstPage: previous ? firstPage - 1 : firstPage,
      nextPage: previous ? nextPage : (hasMore ? pagination.nextPage : null),
    );
  }
}

/// One independent list per feed, archive or release tab.
final class TorrentListSM extends StateManager<TorrentState> {
  final ITorrentRepository _repository;
  final int? _releaseId;
  final int _limit;
  bool _pending = false;

  TorrentListSM({
    required this._repository,
    this._releaseId,
    this._limit = 20,
    int initialPage = 1,
  }) : assert(initialPage > 0),
       super(
         TorrentState._(
           status: TorrentStatus.loading,
           firstPage: initialPage,
           nextPage: initialPage,
         ),
       );

  /// Requests the next page once, even if the user taps twice before a frame.
  Future<void> load({bool previous = false}) async {
    if (previous && (state.firstPage == 1 || state.items.isEmpty)) return;
    final page = previous ? state.firstPage - 1 : state.nextPage;
    if (page == null || _pending || isClosed) return;

    _pending = true;
    try {
      await handle((emit) async {
        emit(state._withStatus(TorrentStatus.loading, previous: previous));
        try {
          final id = _releaseId;
          final result = id == null
              ? await _repository.latest(page: page, limit: _limit)
              : await _repository.forRelease(id);
          emit(state._merge(result, previous: previous));
        } on Exception catch (error, stackTrace) {
          emit(state._withStatus(TorrentStatus.error, previous: previous));
          addError(error, stackTrace);
        }
      });
    } finally {
      _pending = false;
    }
  }
}
