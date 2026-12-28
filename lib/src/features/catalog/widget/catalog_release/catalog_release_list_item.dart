import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/catalog/widget/scope/catalog_scope.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/library_actions.dart';
import 'package:material_ui/material_ui.dart';

class CatalogReleaseListItem extends StatelessWidget {
  final AnimeReleaseModel animeRelease;

  const CatalogReleaseListItem({
    required this.animeRelease,
    super.key,
  });

  /// Estimated extent for the scroll cache. Text can grow beyond this height.
  static const double height = 220 + 24;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    shape: context.resolver.cardShape,
    clipBehavior: Clip.hardEdge,
    child: InkWell(
      onTap: () => _onTap(context),
      borderRadius: context.resolver.cardBorderRadius,
      child: Padding(
        padding: const .all(12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 440;
            final poster = _Poster(animeRelease.poster, compact: compact);
            final title = _Name(animeRelease.name);
            final actions = LibraryActions(
              releaseId: animeRelease.id,
              compact: compact,
            );
            final details = _YearSeasonAndGenres(animeRelease);
            final description = _Description(animeRelease.description);
            if (compact) {
              return Column(
                crossAxisAlignment: .start,
                mainAxisSize: .min,
                spacing: 10,
                children: [
                  Row(
                    spacing: 12,
                    children: [
                      poster,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: .start,
                          mainAxisSize: .min,
                          children: [title, actions],
                        ),
                      ),
                    ],
                  ),
                  details,
                  description,
                ],
              );
            }
            return Row(
              crossAxisAlignment: .start,
              spacing: 16,
              children: [
                poster,
                Expanded(
                  child: Column(
                    crossAxisAlignment: .start,
                    mainAxisSize: .min,
                    spacing: 10,
                    children: [title, details, description, actions],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );

  void _onTap(BuildContext context) {
    final wm = CatalogScope.catalogReleaseWMOf(
      context,
      listen: false,
    );

    return wm.openRelease(animeRelease.alias);
  }
}

class _Poster extends StatelessWidget {
  final PosterPreviewModel releasePoster;

  final bool compact;

  const _Poster(this.releasePoster, {required this.compact});

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: context.resolver.cardBorderRadius,
    child: SizedBox(
      width: compact ? 90 : 155,
      height: compact ? 128 : 220,
      child: StorageNetworkImage(
        src: releasePoster.optimized.src,
        thumbnail: releasePoster.optimized.thumbnail,
      ),
    ),
  );
}

class _Name extends StatelessWidget {
  final AnimeReleaseNameModel animeReleaseName;

  const _Name(this.animeReleaseName);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: .start,
      mainAxisSize: .min,
      spacing: 2,
      children: [
        Text(
          animeReleaseName.main,
          textAlign: TextAlign.start,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (animeReleaseName.english case final english?
            when english.trim().isNotEmpty)
          Text(
            english,
            textAlign: TextAlign.start,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
      ],
    );
  }
}

class _YearSeasonAndGenres extends StatelessWidget {
  final AnimeReleaseModel animeRelease;

  const _YearSeasonAndGenres(this.animeRelease);

  @override
  Widget build(BuildContext context) {
    final yearSeasonLabel = animeRelease.yearSeasonTypeAgeLabel;
    final genresLabel = animeRelease.genresLabel;

    if (yearSeasonLabel.isEmpty && genresLabel.isEmpty) {
      return const SizedBox.shrink();
    }

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        if (yearSeasonLabel.isNotEmpty) _InfoChip(yearSeasonLabel),
        if (genresLabel.isNotEmpty) _InfoChip(genresLabel),
      ],
    );
  }
}

class _Description extends StatelessWidget {
  final String? text;

  const _Description(this.text);

  @override
  Widget build(BuildContext context) {
    final value = text;

    if (value == null || value.isEmpty) {
      return const SizedBox.shrink();
    }

    return Text(
      value,
      textAlign: TextAlign.start,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      maxLines: 5,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String text;

  const _InfoChip(this.text);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: .circular(8),
        border: .all(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const .symmetric(horizontal: 10, vertical: 5),
        child: Text(
          text,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
