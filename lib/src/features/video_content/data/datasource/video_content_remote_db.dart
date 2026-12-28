import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/domain/repository/video_content_repository.dart';
import 'package:meta/meta.dart';

/// {@template i_video_content_remote_db}
/// Paginated video archive.
/// {@endtemplate}
abstract interface class IVideoContentRemoteDB {
  Future<VideoPage> readPage({required int page, required int limit});
}

/// GET /media/videos returns a data/meta object only when page is supplied.
/// See responses.v1.media.videos.paginated at <https://aniliberty.top/api/docs/v1>.
@immutable
class VideoContentRemoteDB implements IVideoContentRemoteDB {
  final AppNetwork _appNetwork;

  const VideoContentRemoteDB({required this._appNetwork});

  @override
  Future<VideoPage> readPage({required int page, required int limit}) async {
    final response = await _appNetwork.coreV2.get<Map<String, Object?>>(
      '/media/videos',
      queryParameters: {'limit': limit, 'page': page},
    );
    final data = response.data;
    if (data case {
      'data': final List<Object?> items,
      'meta': final Map<String, Object?> meta,
    }) {
      return (
        videos: MediaVideoContentsModel.fromJson({
          'media_video_contents': items,
        }),
        pagination: AnimeCommonMetaModel.fromJson(meta).pagination,
      );
    }
    throw const FormatException('Invalid video page');
  }
}
