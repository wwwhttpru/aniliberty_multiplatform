import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/scope/scope.dart';
import 'package:material_ui/material_ui.dart';

class FranchiseListItem extends StatelessWidget {
  final AnimeFranchiseModel animeFranchise;

  const FranchiseListItem({required this.animeFranchise, super.key});

  @override
  Widget build(BuildContext context) {
    final info = _FranchiseInfo(animeFranchise);
    final cover = _FranchiseCover(animeFranchise.image);
    final windowSize = context.windowSize;
    final coverWidth = windowSize.isMediumWidth ? 224.0 : 320.0;

    return Card(
      margin: EdgeInsets.zero,
      shape: context.resolver.cardShape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openFranchise(context),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: windowSize.isCompactWidth
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [info, cover],
                )
              : Row(
                  spacing: 16,
                  children: [
                    Expanded(child: info),
                    SizedBox(
                      width: coverWidth,
                      child: cover,
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  void _openFranchise(BuildContext context) {
    final navigator = FranchisesScope.navigationInteractorOf(
      context,
      listen: false,
    );

    return navigator.openFranchiseById(animeFranchise.id);
  }
}

class _FranchiseInfo extends StatelessWidget {
  final AnimeFranchiseModel franchise;

  const _FranchiseInfo(this.franchise);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondaryStyle = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                franchise.name,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (franchise.rating case final rating?) ...[
              const Icon(Icons.star_rounded, size: 18),
              Text(rating.toStringAsFixed(1)),
            ],
          ],
        ),
        if (franchise.nameEnglish.isNotEmpty)
          Text(franchise.nameEnglish, style: secondaryStyle),
        const SizedBox(height: 4),
        Text(
          franchise.partsAndEpisodesLabel,
          style: theme.textTheme.titleMedium,
        ),
        Text(franchise.yearsAndDurationLabel, style: secondaryStyle),
      ],
    );
  }
}

class _FranchiseCover extends StatelessWidget {
  final PosterPreviewModel image;

  const _FranchiseCover(this.image);

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: context.resolver.cardBorderRadius,
    child: AspectRatio(
      aspectRatio: 16 / 9,
      child: StorageNetworkImage(
        src: image.optimized.src,
        thumbnail: image.optimized.thumbnail,
      ),
    ),
  );
}
