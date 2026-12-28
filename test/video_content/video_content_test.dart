import 'dart:async';

import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/widget/player/video_preview.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'the archive retries a failed page and keeps previously loaded content',
    () async {
      final repository = _Videos();
      final manager = VideoContentSM(repository: repository, limit: 2);
      addTearDown(manager.close);
      await manager.read();
      await manager.read();
      expect(
        manager.state.mapOrNull(success: (success) => success.more),
        VideoPageStatus.failed,
      );
      expect(_ids(manager.state), [1, 2]);
      await manager.read();
      await manager.read();
      expect(_ids(manager.state), [1, 2, 3]);
      expect(repository.pages, [1, 2, 2]);
    },
  );

  test(
    'an archive link loads the requested range and retries previous pages',
    () async {
      final repository = _Videos(totalPages: 3);
      final manager = VideoContentSM(repository: repository, limit: 28);
      addTearDown(manager.close);
      await manager.openAt(2);
      await manager.read(previous: true);
      expect(manager.state.firstPage, 2);
      expect(
        manager.state.mapOrNull(success: (s) => s.requestingPrevious),
        isTrue,
      );
      expect(_ids(manager.state), [2, 3]);
      await manager.read(previous: true);
      expect(manager.state.firstPage, 1);
      expect(_ids(manager.state), [1, 2, 3]);
      await manager.read();
      expect(_ids(manager.state), [1, 2, 3, 4]);
      expect(repository.pages, [2, 1, 1, 3]);
      expect(repository.limits, everyElement(28));
    },
  );

  test(
    'returning to page one supersedes a pending linked video request',
    () async {
      final repository = _PendingVideos();
      final manager = VideoContentSM(repository: repository, limit: 28);
      addTearDown(manager.close);
      final pending = manager.openAt(2);
      await repository.started.future;
      await manager.openAt(1);
      repository.resume.complete();
      await pending;
      expect(_ids(manager.state), [1]);
      expect(manager.state.firstPage, 1);
    },
  );

  test('an official embed requires a matching source ID', () {
    const id = 'aBC_1234-qx';
    final source = Uri.parse('https://www.youtube.com/watch?v=$id');
    expect(
      youtubeEmbedUri(source, id)?.toString(),
      'https://www.youtube.com/embed/$id?playsinline=1',
    );
    expect(youtubeEmbedUri(source, 'aBC_1234-yy'), isNull);
    expect(
      youtubeEmbedUri(Uri.parse('https://not-youtube.com/watch?v=$id'), id),
      isNull,
    );
    expect(youtubeEmbedUri(Uri.parse('https://youtu.be/abcd'), 'abcd'), isNull);
  });
}

Iterable<int>? _ids(VideoContentState state) => state.mapOrNull(
  success: (success) =>
      success.mediaVideoContents.mediaVideoContents.map((item) => item.id),
);

class _Videos implements IVideoContentRepository {
  final pages = <int>[];
  final limits = <int>[];
  final int totalPages;

  _Videos({this.totalPages = 2});

  @override
  Future<VideoPage> loadPage({required int page, required int limit}) async {
    pages.add(page);
    limits.add(limit);
    if (pages.length == 2) throw Exception('offline');
    return (
      videos: MediaVideoContentsModel(
        mediaVideoContents: [_video(page), _video(page + 1)],
      ),
      pagination: AnimeCommonPaginationModel(
        currentPage: page,
        totalPages: totalPages,
        perPage: limit,
        total: 4,
        count: 2,
      ),
    );
  }
}

MediaVideoContentModel _video(int id) => MediaVideoContentModel(
  id: id,
  url: 'https://example.org/$id',
  videoId: 'video-$id',
  title: 'Clip $id',
  createdAt: '2026-01-01',
  updatedAt: '2026-01-01',
  isAnnounce: false,
  image: const PosterPreviewModel(optimized: PosterPreviewOptimizedModel()),
  origin: const MediaVideoOriginModel(
    id: 'origin',
    url: 'https://example.org',
    title: 'Origin',
    description: 'Videos',
    type: VideoOriginTypeModel(
      value: 'YOUTUBE_PLAYLIST',
      description: 'Playlist',
    ),
    isAnnounce: false,
  ),
);

class _PendingVideos implements IVideoContentRepository {
  final started = Completer<void>();
  final resume = Completer<void>();

  @override
  Future<VideoPage> loadPage({required int page, required int limit}) async {
    if (page == 2) {
      started.complete();
      await resume.future;
    }
    return (
      videos: MediaVideoContentsModel(mediaVideoContents: [_video(page)]),
      pagination: AnimeCommonPaginationModel(
        currentPage: page,
        totalPages: 2,
        perPage: limit,
        total: 2,
        count: 1,
      ),
    );
  }
}
