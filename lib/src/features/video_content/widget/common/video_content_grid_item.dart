import 'dart:async';

import 'package:aniliberty_multiplatform/src/common/widget/open_external_link.dart';
import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/video_content/widget/player/video_preview.dart';
import 'package:material_ui/material_ui.dart';

/// {@template video_content_grid_item}
/// Grid item widget for displaying video content in Material 3 style.
/// {@endtemplate}
class VideoContentGridItem extends StatelessWidget {
  /// Video content model to display
  final MediaVideoContentModel videoContent;

  /// {@macro video_content_grid_item}
  const VideoContentGridItem({
    required this.videoContent,
    super.key,
  });

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    shape: context.resolver.cardShape,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => showVideoPreview(context, videoContent),
      borderRadius: context.resolver.cardBorderRadius,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                _Poster(videoContent.image),
                if (showDesktopVideoSource)
                  Align(
                    alignment: Alignment.topRight,
                    child: IconButton.filledTonal(
                      tooltip: 'Открыть в источнике',
                      onPressed: () => _openSource(context),
                      icon: const Icon(Icons.open_in_new),
                    ),
                  ),
                const Center(
                  child: Icon(
                    Icons.play_circle_fill,
                    size: 46,
                    color: Colors.white,
                    shadows: [Shadow(blurRadius: 6)],
                  ),
                ),
              ],
            ),
          ),
          _Description(
            title: videoContent.title,
            origin: videoContent.origin.title,
            views: videoContent.views,
            comments: videoContent.comments,
          ),
        ],
      ),
    ),
  );

  void _openSource(BuildContext context) {
    final source = Uri.tryParse(videoContent.url);
    if (source != null) unawaited(openExternalLink(context, source));
  }
}

/// Poster image widget for video content.
class _Poster extends StatelessWidget {
  /// Poster preview model containing image data
  final PosterPreviewModel image;

  const _Poster(this.image);

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: StorageNetworkImage(
      src: image.optimized.preview,
      thumbnail: image.optimized.thumbnail,
    ),
  );
}

/// Description section widget for video content.
class _Description extends StatelessWidget {
  /// Video content title
  final String title;
  final String origin;

  /// Number of views
  final int? views;

  /// Number of comments
  final int? comments;

  const _Description({
    required this.title,
    required this.origin,
    required this.views,
    required this.comments,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(12),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        _Title(text: title),
        Text(
          origin,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        _ViewsAndCommentsInfo(
          comments: comments?.toString() ?? '-',
          views: views?.toString() ?? '-',
        ),
      ],
    ),
  );
}

/// Title text widget for video content.
class _Title extends StatelessWidget {
  /// Title text to display
  final String text;

  const _Title({required this.text});

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.start,
    style: Theme.of(context).textTheme.titleSmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurface,
      fontWeight: FontWeight.w500,
    ),
    maxLines: 3,
    overflow: TextOverflow.ellipsis,
  );
}

/// Widget displaying views and comments information.
class _ViewsAndCommentsInfo extends StatelessWidget {
  /// Number of comments as string
  final String comments;

  /// Number of views as string
  final String views;

  const _ViewsAndCommentsInfo({
    required this.views,
    required this.comments,
  });

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      Flexible(
        child: _InfoItem(
          icon: Icons.comment,
          text: comments,
        ),
      ),
      Flexible(
        child: _InfoItem(
          icon: Icons.visibility,
          text: views,
        ),
      ),
    ],
  );
}

/// Individual info item widget with icon and text.
class _InfoItem extends StatelessWidget {
  /// Icon to display
  final IconData icon;

  /// Text to display
  final String text;

  const _InfoItem({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 4,
    children: [
      Icon(
        icon,
        size: 16,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      Flexible(
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  );
}
