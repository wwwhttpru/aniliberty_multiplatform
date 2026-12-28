import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';

/// One batch of videos in newest-first order.
typedef VideoPage = ({
  MediaVideoContentsModel videos,
  AnimeCommonPaginationModel pagination,
});

/// {@template i_video_content_repository}
/// Repository for team videos and announcements.
/// {@endtemplate}
abstract interface class IVideoContentRepository {
  /// Requests a one-based page of videos from the archive.
  Future<VideoPage> loadPage({required int page, required int limit});
}
