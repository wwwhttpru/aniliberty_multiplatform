import 'package:aniliberty_multiplatform/src/features/torrents/domain/torrent.dart';

/// Public distributions, ordered as on the AniLiberty website.
abstract interface class ITorrentRepository {
  /// Loads a one-based page of the latest distributions.
  Future<TorrentList> latest({required int page, required int limit});

  /// Loads the full list for one release.
  Future<TorrentList> forRelease(int releaseId);
}
