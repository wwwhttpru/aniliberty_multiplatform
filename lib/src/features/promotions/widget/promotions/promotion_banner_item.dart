import 'dart:async';

import 'package:aniliberty_multiplatform/src/common/widget/open_external_link.dart';
import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/app/router/site_link.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:material_ui/material_ui.dart';

class PromotionBannerItem extends StatelessWidget {
  final MediaPromotionModel mediaPromotion;

  const PromotionBannerItem({required this.mediaPromotion, super.key});

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: Stack(
      fit: StackFit.expand,
      children: [
        _Poster(mediaPromotion.image),
        _Overlay(hasOverlay: mediaPromotion.hasOverlay),
        _ContentLayout(mediaPromotion: mediaPromotion),
      ],
    ),
  );
}

class _Poster extends StatelessWidget {
  final PosterPreviewModel image;

  const _Poster(this.image);

  @override
  Widget build(BuildContext context) => StorageNetworkImage(
    src: image.optimized.src,
    thumbnail: image.optimized.thumbnail,
  );
}

class _Overlay extends StatelessWidget {
  final bool hasOverlay;

  const _Overlay({required this.hasOverlay});

  @override
  Widget build(BuildContext context) {
    if (!hasOverlay) {
      return const SizedBox.shrink();
    }

    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xD9101010), Color(0xD9000000)],
          stops: [0, 1],
        ),
      ),
      child: SizedBox.expand(),
    );
  }
}

class _ContentLayout extends StatelessWidget {
  final MediaPromotionModel mediaPromotion;

  const _ContentLayout({required this.mediaPromotion});

  @override
  Widget build(BuildContext context) {
    final release = mediaPromotion.release;
    final title = mediaPromotion.title ?? release?.name.main;
    final description = mediaPromotion.description ?? release?.description;
    final textTheme = Theme.of(context).textTheme;
    final body = textTheme.bodySmall?.copyWith(color: Colors.white);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 56),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.end,
        spacing: 8,
        children: [
          if (mediaPromotion.isAd)
            Text(
              mediaPromotion.adLabel,
              style: body,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  if (title != null)
                    Text(
                      title,
                      style: textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  if (release != null) ...[
                    Text(release.yearSeasonTypeAgeLabel, style: body),
                    if (release.genresLabel.isNotEmpty)
                      Text(release.genresLabel, style: body),
                  ],
                  if (description != null) Text(description, style: body),
                ],
              ),
            ),
          ),
          if (release != null)
            FilledButton.icon(
              onPressed: () => _openRelease(context, release.alias),
              label: const Text('Смотреть'),
              icon: const Icon(Icons.play_arrow),
            )
          else if (mediaPromotion.link case final link?)
            FilledButton.icon(
              onPressed: () => _openLink(context, link),
              label: Text(
                mediaPromotion.actionLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              icon: const Icon(Icons.open_in_new),
            ),
        ],
      ),
    );
  }

  void _openRelease(BuildContext context, String alias) =>
      ReleasesScope.navigationInteractorOf(
        context,
        listen: false,
      ).openRelease(alias);

  void _openLink(BuildContext context, Uri link) {
    final destination = SiteLink.tryParse(link.toString());
    if (destination != null) {
      destination.open(context);
      return;
    }
    unawaited(openExternalLink(context, link));
  }
}

/// Presentation rules for external campaigns and informational slides.
extension PromotionDetails on MediaPromotionModel {
  Uri? get link {
    final raw = url;
    if (raw == null || release != null) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null || !isSupportedLink(uri)) return null;
    return uri;
  }

  String get actionLabel {
    final label = urlLabel?.trim();
    return label == null || label.isEmpty ? 'Открыть сайт' : label;
  }

  String get adLabel => [
    'Реклама',
    if (adOrigin case final origin? when origin.trim().isNotEmpty) origin,
    if (adErid case final erid? when erid.trim().isNotEmpty) 'erid: $erid',
  ].join(' · ');
}
