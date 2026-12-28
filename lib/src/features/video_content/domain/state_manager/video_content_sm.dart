import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/domain/repository/video_content_repository.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/domain/state/video_content_state.dart';
import 'package:yx_state/yx_state.dart';
import 'package:yx_state_transformers/yx_state_transformers.dart';

/// {@template video_content_sm}
/// Keeps an archive window across route changes. A different entry page
/// replaces any pending request and starts a fresh window.
/// {@endtemplate}
class VideoContentSM extends StateManager<VideoContentState> {
  final IVideoContentRepository _repository;
  final int _limit;

  VideoContentSM({required this._repository, required this._limit})
    : super(const VideoContentState.idle(), handler: restartable());

  Future<void> openAt(int firstPage) async {
    if (state.firstPage == firstPage && (state.isProgress || state.isSuccess)) {
      return;
    }
    await _load(VideoContentState.idle(firstPage: firstPage), previous: false);
  }

  /// On failure the next request in this direction retries the same page.
  Future<void> read({bool previous = false}) async {
    final before = state;
    final success = before.mapOrNull(success: (value) => value);
    if (before.isProgress || success?.more == VideoPageStatus.loading) return;
    if (previous && (before.firstPage <= 1 || success == null)) return;
    if (!previous && (success?.pagination.isEndOfPage ?? false)) return;
    await _load(before, previous: previous);
  }

  Future<void> _load(VideoContentState before, {required bool previous}) =>
      handle((emit) async {
        final loaded = before.mapOrNull(success: (value) => value);
        final page = previous
            ? before.firstPage - 1
            : loaded?.pagination.nextPage ?? before.firstPage;
        if (loaded == null) {
          emit(VideoContentState.progress(firstPage: before.firstPage));
        } else {
          emit(
            loaded.copyWith(
              more: VideoPageStatus.loading,
              requestingPrevious: previous,
            ),
          );
        }
        try {
          final result = await _repository.loadPage(page: page, limit: _limit);
          if (emit.isDone) return;
          final existing = loaded?.mediaVideoContents.mediaVideoContents;
          final fetched = result.videos.mediaVideoContents;
          final items = previous
              ? [...fetched, ...?existing]
              : [...?existing, ...fetched];
          final seen = <int>{};
          emit(
            VideoContentState.success(
              firstPage: previous ? page : before.firstPage,
              mediaVideoContents: MediaVideoContentsModel(
                mediaVideoContents: items
                    .where((item) => seen.add(item.id))
                    .toList(growable: false),
              ),
              pagination: previous && loaded != null
                  ? loaded.pagination
                  : result.pagination,
            ),
          );
        } on Exception catch (error, stackTrace) {
          if (emit.isDone) return;
          if (loaded == null) {
            emit(VideoContentState.error(firstPage: before.firstPage));
          } else {
            emit(
              loaded.copyWith(
                more: VideoPageStatus.failed,
                requestingPrevious: previous,
              ),
            );
          }
          addError(error, stackTrace);
        }
      }, identifier: 'read');
}
