import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'torrent.freezed.dart';
part 'torrent.g.dart';

/// Public metadata, without the file itself.
/// See models.anime.torrents.v1.torrent at <https://aniliberty.top/api/docs/v1>.
@freezed
abstract class Torrent with _$Torrent {
  const factory Torrent({
    required int id,
    required int size,
    required String label,
    required int seeders,
    required int leechers,
    required AnimeReleaseModel release,
    @JsonKey(name: 'updated_at') required DateTime updatedAt,
    @JsonKey(name: 'torrent_members') required List<TorrentMember> members,
    @JsonKey(name: 'completed_times') int? completedTimes,
    @JsonKey(name: 'is_hardsub') bool? isHardsub,
    int? bitrate,
    String? magnet,
    String? description,
    TorrentAttribute? type,
    TorrentAttribute? color,
    TorrentAttribute? codec,
    TorrentAttribute? quality,
  }) = _Torrent;

  factory Torrent.fromJson(Map<String, Object?> json) =>
      _$TorrentFromJson(json);
}

/// Display label for a format, video codec, color depth or resolution.
@freezed
abstract class TorrentAttribute with _$TorrentAttribute {
  const factory TorrentAttribute({String? description}) = _TorrentAttribute;

  factory TorrentAttribute.fromJson(Map<String, Object?> json) =>
      _$TorrentAttributeFromJson(json);
}

/// A team member credited for preparing the distribution.
@freezed
abstract class TorrentMember with _$TorrentMember {
  const factory TorrentMember({
    required String nickname,
    required TorrentAttribute role,
    @JsonKey(name: 'external_url') String? externalUrl,
  }) = _TorrentMember;

  factory TorrentMember.fromJson(Map<String, Object?> json) =>
      _$TorrentMemberFromJson(json);
}

/// A page of the global feed, or the complete list for a single release.
@freezed
abstract class TorrentList with _$TorrentList {
  const factory TorrentList({
    required List<Torrent> data,
    AnimeCommonMetaModel? meta,
  }) = _TorrentList;

  factory TorrentList.fromJson(Map<String, Object?> json) =>
      _$TorrentListFromJson(json);
}
