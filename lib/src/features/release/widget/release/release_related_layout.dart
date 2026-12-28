import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/scope/releases_scope.dart';
import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps the viewing order available even if recommendations fail, and vice versa.
class ReleaseRelatedLayout extends StatefulWidget {
  final int releaseId;

  const ReleaseRelatedLayout({required this.releaseId, super.key});

  @override
  State<ReleaseRelatedLayout> createState() => _ReleaseRelatedLayoutState();
}

class _ReleaseRelatedLayoutState extends State<ReleaseRelatedLayout> {
  late Future<AnimeFranchisesModel> _franchises;
  late Future<AnimeReleasesModel> _recommendations;

  @override
  void initState() {
    super.initState();
    _loadFranchises();
    _loadRecommendations();
  }

  void _loadFranchises() {
    final scope = ReleasesScope.containerOf(context, listen: false);
    _franchises = scope.franchisesRepository
        .readFranchisesByReleaseIdFromNetwork(
          releaseId: widget.releaseId,
        );
  }

  void _loadRecommendations() {
    final scope = ReleasesScope.containerOf(context, listen: false);
    _recommendations = scope.releaseRepository.recommended(widget.releaseId);
  }

  void _retryFranchises() => setState(_loadFranchises);
  void _retryRecommendations() => setState(_loadRecommendations);

  @override
  Widget build(BuildContext context) => SliverMainAxisGroup(
    slivers: [
      FutureBuilder<AnimeFranchisesModel>(
        future: _franchises,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _Retry(
              label: 'Загрузить франшизы',
              onRetry: _retryFranchises,
            );
          }
          final franchises = snapshot.data?.franchises;
          if (franchises == null) return const _Loading();
          if (franchises.isEmpty) return const _Title('Других частей нет');

          return SliverMainAxisGroup(
            slivers: [
              for (final franchise in franchises)
                _Franchise(franchise: franchise, releaseId: widget.releaseId),
            ],
          );
        },
      ),
      const _Title('Рекомендуем'),
      FutureBuilder<AnimeReleasesModel>(
        future: _recommendations,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _Retry(
              label: 'Загрузить рекомендации',
              onRetry: _retryRecommendations,
            );
          }
          final releases = snapshot.data?.releases;
          if (releases == null) return const _Loading();
          if (releases.isEmpty) return const _Title('Похожих релизов пока нет');

          return SliverList.builder(
            itemCount: releases.length,
            itemBuilder: (context, index) {
              final release = releases.elementAtOrNull(index);
              if (release == null) return null;
              return _ReleaseTile(release: release);
            },
          );
        },
      ),
    ],
  );
}

class _Franchise extends StatelessWidget {
  final AnimeFranchiseModel franchise;
  final int releaseId;

  const _Franchise({required this.franchise, required this.releaseId});

  @override
  Widget build(BuildContext context) {
    final parts = franchise.franchiseReleases?.sortedBy<num>(
      (part) => part.sortOrder,
    );
    return SliverMainAxisGroup(
      slivers: [
        _Title('Порядок просмотра · ${franchise.name}'),
        if (parts == null || parts.isEmpty)
          const _Title('Список частей недоступен')
        else
          SliverList.builder(
            itemCount: parts.length,
            itemBuilder: (context, index) {
              final part = parts.elementAtOrNull(index);
              if (part == null) return null;
              return _ReleaseTile(
                release: part.release,
                order: index + 1,
                current: part.releaseId == releaseId,
              );
            },
          ),
      ],
    );
  }
}

class _ReleaseTile extends StatelessWidget {
  final AnimeReleaseModel release;
  final int? order;
  final bool current;

  const _ReleaseTile({required this.release, this.order, this.current = false});

  @override
  Widget build(BuildContext context) {
    final title = release.name.main;
    return ListTile(
      leading: SizedBox(
        width: 42,
        child: ClipRRect(
          borderRadius: context.resolver.splashBorderRadius,
          child: StorageNetworkImage(src: release.poster.optimized.src),
        ),
      ),
      title: Text(order == null ? title : '$order. $title'),
      subtitle: Text(release.yearSeasonTypeAgeLabel),
      selected: current,
      trailing: Icon(
        current ? Icons.check_circle_outline : Icons.chevron_right,
      ),
      onTap: current ? null : () => _open(context),
    );
  }

  void _open(BuildContext context) => ReleasesScope.navigationInteractorOf(
    context,
    listen: false,
  ).openRelease(release.alias);
}

class _Title extends StatelessWidget {
  final String text;

  const _Title(this.text);

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

class _Retry extends StatelessWidget {
  final String label;
  final VoidCallback onRetry;

  const _Retry({required this.label, required this.onRetry});

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: Center(
      child: TextButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh),
        label: Text(label),
      ),
    ),
  );
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const SliverToBoxAdapter(
    child: LinearProgressIndicator(),
  );
}
