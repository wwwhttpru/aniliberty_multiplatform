import 'dart:async';

import 'package:aniliberty_multiplatform/src/common/widget/open_external_link.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/widget/player/video_preview_native.dart'
    if (dart.library.js_interop) 'package:aniliberty_multiplatform/src/features/video_content/widget/player/video_preview_web.dart';
import 'package:material_ui/material_ui.dart';

/// Builds only official YouTube embeds. Other sources keep their original URL.
Uri? youtubeEmbedUri(Uri source, String videoId) {
  const sources = {
    'www.youtube.com',
    'youtube.com',
    'm.youtube.com',
    'youtu.be',
  };
  if (!isSupportedLink(source) || !sources.contains(source.host)) return null;
  if (!RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(videoId)) return null;
  final sourceId = source.host == 'youtu.be'
      ? source.pathSegments.firstOrNull
      : source.queryParameters['v'];
  if (sourceId != videoId) return null;
  return Uri.https('www.youtube.com', '/embed/$videoId', {'playsinline': '1'});
}

bool get showDesktopVideoSource => !supportsEmbed;

/// Keeps the source available even when the owner disabled embedding.
void showVideoPreview(BuildContext context, MediaVideoContentModel video) {
  final source = Uri.tryParse(video.url);
  if (source == null || !isSupportedLink(source)) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Видео недоступно')));
    return;
  }
  final embed = youtubeEmbedUri(source, video.videoId);
  if (embed == null) {
    unawaited(openExternalLink(context, source));
    return;
  }
  if (!supportsEmbed) {
    unawaited(_openWindow(context, video.videoId, source));
    return;
  }
  unawaited(
    showDialog<void>(
      context: context,
      builder: (context) =>
          _VideoDialog(embed: embed, source: source, title: video.title),
    ),
  );
}

Future<void> _openWindow(BuildContext context, String id, Uri source) async {
  final opened = await openDesktopVideo(id);
  if (!opened && context.mounted) await openExternalLink(context, source);
}

class _VideoDialog extends StatelessWidget {
  final Uri embed;
  final Uri source;
  final String title;

  const _VideoDialog({
    required this.embed,
    required this.source,
    required this.title,
  });

  @override
  Widget build(BuildContext context) => Dialog(
    clipBehavior: Clip.antiAlias,
    insetPadding: const EdgeInsets.all(12),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 960),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: const CloseButton(),
          ),
          Flexible(
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: VideoEmbed(uri: embed),
            ),
          ),
          TextButton.icon(
            onPressed: () => _openSource(context),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Открыть в источнике'),
          ),
        ],
      ),
    ),
  );

  void _openSource(BuildContext context) =>
      unawaited(openExternalLink(context, source));
}
