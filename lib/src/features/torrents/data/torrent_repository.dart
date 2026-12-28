import 'package:aniliberty_multiplatform/src/core/network/network.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/domain/torrent.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/domain/torrent_repository.dart';

/// GET /anime/torrents and /anime/torrents/release/{releaseId}.
/// See <https://aniliberty.top/api/docs/v1>.
final class TorrentRepository implements ITorrentRepository {
  final AppNetwork _network;

  const TorrentRepository({required this._network});

  @override
  Future<TorrentList> latest({required int page, required int limit}) async {
    final response = await _network.coreV2.get<Map<String, Object?>>(
      '/anime/torrents',
      queryParameters: {'page': page, 'limit': limit},
    );
    final data = response.data;
    if (data == null) {
      throw const FormatException('Missing torrents response');
    }

    final result = TorrentList.fromJson(data);
    if (result.meta?.pagination.currentPage != page) {
      throw const FormatException('Unexpected torrents page');
    }

    return result;
  }

  @override
  Future<TorrentList> forRelease(int releaseId) async {
    final response = await _network.coreV2.get<List<Object?>>(
      '/anime/torrents/release/$releaseId',
    );
    final data = response.data;
    if (data == null) {
      throw const FormatException('Missing release torrents response');
    }

    return TorrentList.fromJson({'data': data});
  }
}
