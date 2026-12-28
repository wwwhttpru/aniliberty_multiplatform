import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/player_hls.dart';

/// {@template video_quality}
/// Video quality enum
/// {@endtemplate}
enum VideoQuality {
  /// Select a variant from playback and buffering feedback.
  auto('auto'),

  /// Full HD (1080p) quality
  fhd('fhd'),

  /// HD (720p) quality
  hd('hd'),

  /// SD (standard definition) quality
  sd('sd');

  /// Get the name of the quality
  String get name => switch (this) {
    auto => 'Авто',
    fhd => '1080p',
    hd => '720p',
    sd => '480p',
  };

  /// Whether the quality is available in the given HLS
  ///
  /// Use this to determine if the quality is available in the given HLS
  bool hasQualityByHls(PlayerHls hls) {
    if (this != auto) return streamUri(hls) != null;
    return [
          hd,
          sd,
          fhd,
        ].map((quality) => quality.streamUri(hls)).nonNulls.toSet().length >
        1;
  }

  /// Accepts only absolute network URLs supplied by the release API.
  Uri? streamUri(PlayerHls hls) {
    final path = switch (this) {
      auto => null,
      fhd => hls.fhd,
      hd => hls.hd,
      sd => hls.sd,
    };
    if (path == null) return null;
    final uri = Uri.tryParse(path);
    if (uri == null || uri.host.isEmpty) return null;
    if (uri.scheme != 'https' && uri.scheme != 'http') return null;
    return uri;
  }

  /// Prefer the viewer's choice, then HD, SD and finally Full HD.
  VideoQuality? resolve(PlayerHls hls) {
    for (final quality in [this, hd, sd, fhd]) {
      if (quality.streamUri(hls) != null) return quality;
    }
    return null;
  }

  /// {@macro video_quality}
  const VideoQuality(this.code);

  /// Code of the quality
  final String code;
}
