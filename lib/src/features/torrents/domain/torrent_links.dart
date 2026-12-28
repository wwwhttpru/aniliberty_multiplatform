/// Public download and subscription links as specified by
/// GET /anime/torrents/{hashOrId}/file and /rss at
/// <https://aniliberty.top/api/docs/v1>.
final class TorrentLinks {
  final String _apiUrl;

  const TorrentLinks(this._apiUrl);

  Uri file(int id) => Uri.parse('$_apiUrl/anime/torrents/$id/file');

  Uri rss({int? releaseId}) {
    final path = releaseId == null ? '' : '/release/$releaseId';
    return Uri.parse('$_apiUrl/anime/torrents/rss$path');
  }

  /// Rejects links to other protocols in a server-provided magnet field.
  static Uri? magnet(String? value) {
    if (value == null) return null;
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'magnet' || uri.hasAuthority) return null;
    final hash = uri.queryParameters['xt'];
    if (hash == null || !hash.startsWith('urn:btih:')) return null;
    return uri;
  }
}
