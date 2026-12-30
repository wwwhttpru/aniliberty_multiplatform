import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/scope/scope.dart';
import 'package:aniliberty_multiplatform/src/features/franchises/widget/widget_model/franchise_release_cache.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

class FranchiseListItem extends StatelessWidget {
  final AnimeFranchiseModel animeFranchise;
  final FranchiseReleaseCache releaseCache;

  const FranchiseListItem({
    required this.animeFranchise,
    required this.releaseCache,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final info = InkWell(
      onTap: () => _openFranchise(context),
      child: _FranchiseInfo(animeFranchise),
    );
    final posters = _ReleaseStrip(
      franchiseId: animeFranchise.id,
      cache: releaseCache,
    );
    final windowSize = context.windowSize;
    final infoWidth = windowSize.isMediumWidth ? 224.0 : 330.0;

    return Card(
      margin: EdgeInsets.zero,
      shape: context.resolver.cardShape,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: windowSize.isCompactWidth
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [info, posters],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 24,
                children: [
                  SizedBox(width: infoWidth, child: info),
                  Expanded(child: posters),
                ],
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
    final secondaryStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                franchise.name,
                style: theme.textTheme.titleMedium?.copyWith(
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
          style: theme.textTheme.labelLarge,
        ),
        Text(franchise.yearsAndDurationLabel, style: secondaryStyle),
      ],
    );
  }
}

class _ReleaseStrip extends StatefulWidget {
  final String franchiseId;
  final FranchiseReleaseCache cache;

  const _ReleaseStrip({required this.franchiseId, required this.cache});

  @override
  State<_ReleaseStrip> createState() => _ReleaseStripState();
}

class _ReleaseStripState extends State<_ReleaseStrip> {
  Future<List<AnimeReleaseModel>>? _releases;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _releases ??= _loadReleases();
  }

  Future<List<AnimeReleaseModel>> _loadReleases() async {
    final cached = widget.cache.lookup(widget.franchiseId);
    if (cached != null) {
      return cached;
    }

    // Skip rows that only pass through the viewport during a fast fling.
    while (Scrollable.recommendDeferredLoadingForContext(context)) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) {
        return const [];
      }
    }

    return widget.cache.read(widget.franchiseId);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: context.windowSize.isCompactWidth ? 162 : 174,
    child: FutureBuilder(
      future: _releases,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Не удалось загрузить части'));
        }

        final releases = snapshot.data;
        if (releases == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (releases.isEmpty) {
          return const Center(child: Text('Нет доступных частей'));
        }

        return _PosterList(releases);
      },
    ),
  );
}

class _PosterList extends StatelessWidget {
  final List<AnimeReleaseModel> releases;

  const _PosterList(this.releases);

  @override
  Widget build(BuildContext context) {
    final behavior = ScrollConfiguration.of(context);

    return ScrollConfiguration(
      behavior: behavior.copyWith(
        dragDevices: {...behavior.dragDevices, PointerDeviceKind.mouse},
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: releases.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final release = releases.elementAtOrNull(index);
          if (release == null) {
            return null;
          }

          return _ReleasePoster(release);
        },
      ),
    );
  }
}

class _ReleasePoster extends StatelessWidget {
  final AnimeReleaseModel release;

  const _ReleasePoster(this.release);

  @override
  Widget build(BuildContext context) => Tooltip(
    message: release.name.main,
    child: InkWell(
      onTap: () => _openRelease(context),
      child: ClipRRect(
        borderRadius: context.resolver.cardBorderRadius,
        child: AspectRatio(
          aspectRatio: 2 / 3,
          child: Stack(
            fit: StackFit.expand,
            children: [
              StorageNetworkImage(
                src: release.poster.optimized.src,
                thumbnail: release.poster.optimized.thumbnail,
              ),
              if (release.type.description case final type?
                  when release.type.value != 'TV')
                Positioned(
                  left: 6,
                  top: 6,
                  child: Badge(
                    backgroundColor: Colors.black87,
                    textColor: Colors.white,
                    label: Text(type),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );

  void _openRelease(BuildContext context) {
    final navigator = ReleasesScope.navigationInteractorOf(
      context,
      listen: false,
    );

    return navigator.openRelease(release.alias);
  }
}
