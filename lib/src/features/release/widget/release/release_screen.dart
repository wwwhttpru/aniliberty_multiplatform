import 'dart:async';

import 'package:aniliberty_multiplatform/src/common/widget/open_external_link.dart';
import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/comments/widget/comments_screen.dart';
import 'package:aniliberty_multiplatform/src/features/history/widget/episode_progress_actions.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/release_account_actions.dart';
import 'package:aniliberty_multiplatform/src/features/release/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/consumer/consumer.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/release/episode_list.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/release/release_statistics.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/release/release_tabs_layout.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/scope/scope.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/widget_model/widget_model.dart';
import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';

class ReleaseScreen extends StatefulWidget {
  final bool showComments;

  const ReleaseScreen({this.showComments = false, super.key});

  @override
  State<ReleaseScreen> createState() => _ReleaseScreenState();
}

class _ReleaseScreenState extends State<ReleaseScreen> {
  late final IReleaseWM _releaseWM;

  @override
  void initState() {
    super.initState();
    _releaseWM = ReleaseScope.releaseWMOf(context, listen: false);

    _releaseWM.read();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DefaultTabController(
      length: 4,
      child: ReleaseStateBuilder(
        builder: (context, state, _) => AnimateSwitchLayout(
          child: state.map(
            idle: (_) => const _PendingLayout(),
            progress: (_) => const _PendingLayout(),
            success: (value) => widget.showComments
                ? CommentsScreen(
                    releaseId: value.release.id,
                    closed: value.release.isCommentsClosed ?? false,
                  )
                : _SuccessLayout(value.release),
            error: (_) => _PendingLayout(onRetry: _releaseWM.read),
          ),
        ),
      ),
    ),
  );
}

class _PendingLayout extends StatelessWidget {
  final VoidCallback? onRetry;

  const _PendingLayout({this.onRetry});

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      children: [
        Padding(
          padding: context.spacingH,
          child: const BackButtonLayout(),
        ),
        Expanded(
          child: switch (onRetry) {
            null => const ProgressLayout(),
            final retry => SingleChildScrollView(
              child: ErrorLayout(onTap: retry),
            ),
          },
        ),
      ],
    ),
  );
}

class _SuccessLayout extends StatelessWidget {
  final AnimeReleaseModel animeRelease;

  const _SuccessLayout(this.animeRelease);

  @override
  Widget build(BuildContext context) {
    final padding = context.spacingAllOrSa;
    final paddingH = context.spacingHOrSa;
    return ReleaseProgress(
      release: animeRelease,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: padding.copyWith(bottom: 16),
            sliver: const SliverToBoxAdapter(child: BackButtonLayout()),
          ),
          SliverPadding(
            padding: paddingH,
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  _ReleaseHeader(animeRelease),
                  ReleaseStatistics(release: animeRelease),
                  ReleaseAccountActions(release: animeRelease),
                  if (animeRelease.notification case final notice?
                      when notice.trim().isNotEmpty)
                    Card(
                      margin: EdgeInsets.zero,
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      child: ListTile(
                        leading: const Icon(Icons.campaign_outlined),
                        title: Text(notice),
                      ),
                    ),
                  _DescriptionLayout(animeRelease.description),
                  const ReleaseTabsLayout(),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: padding.copyWith(top: 16),
            sliver: ReleaseTabsBodyLayout(animeRelease: animeRelease),
          ),
        ],
      ),
    );
  }
}

class _ReleaseHeader extends StatelessWidget {
  final AnimeReleaseModel release;

  const _ReleaseHeader(this.release);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final poster = _PosterLayout(release);
      final details = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          _ReleaseNameLayout(release),
          _MainLabelsRow(animeRelease: release),
          _InfoCardsGrid(animeRelease: release),
          _PlayActions(release),
        ],
      );
      if (WindowSize(constraints.biggest).isCompactWidth) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [poster, details],
        );
      }

      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          Flexible(child: poster),
          Expanded(child: details),
        ],
      );
    },
  );
}

class _PlayActions extends StatelessWidget {
  final AnimeReleaseModel release;

  const _PlayActions(this.release);

  @override
  Widget build(BuildContext context) {
    final restriction = releaseRestriction(release);
    if (restriction != null) return Text(restriction);

    final episodes = release.episodes;
    final first = episodes == null
        ? null
        : minBy(episodes, (episode) => episode.sortOrder);
    final external = release.externalPlayer;
    final uri = external == null ? null : Uri.tryParse(external);

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (first != null)
          FilledButton.icon(
            onPressed: () => _play(context, first.id),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Смотреть'),
          ),
        if (uri != null &&
            uri.hasAuthority &&
            (uri.scheme.isEmpty || uri.isScheme('https')))
          OutlinedButton.icon(
            onPressed: () => _external(context, uri),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Внешний плеер'),
          ),
      ],
    );
  }

  void _play(BuildContext context, String id) =>
      ReleaseScope.releaseWMOf(context, listen: false).openEpisode(id);

  void _external(BuildContext context, Uri uri) =>
      unawaited(openExternalLink(context, uri.replace(scheme: 'https')));
}

class _PosterLayout extends StatelessWidget {
  final AnimeReleaseModel animeRelease;

  const _PosterLayout(this.animeRelease);

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: context.resolver.adaptive(compact: 8, expanded: 12, large: 12),
    shape: context.resolver.cardShape,
    child: ClipRRect(
      borderRadius: context.resolver.cardBorderRadius,
      child: SizedBox(
        width: context.resolver.adaptive(
          compact: null,
          expanded: 340,
          large: 380,
        ),
        height: context.resolver.adaptive(
          compact: 400,
          expanded: 460,
          large: 520,
        ),
        child: Tooltip(
          message: 'Открыть постер',
          child: InkWell(
            onTap: () => _openPoster(context),
            child: StorageNetworkImage(
              src: animeRelease.poster.optimized.src,
              thumbnail: animeRelease.poster.optimized.thumbnail,
            ),
          ),
        ),
      ),
    ),
  );

  void _openPoster(BuildContext context) {
    unawaited(
      showDialog<void>(
        context: context,
        builder: (context) => Dialog.fullscreen(
          child: SafeArea(
            child: Stack(
              children: [
                Positioned.fill(
                  child: InteractiveViewer(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 2 / 3,
                        child: StorageNetworkImage(
                          src:
                              animeRelease.poster.src ??
                              animeRelease.poster.optimized.src,
                        ),
                      ),
                    ),
                  ),
                ),
                const Positioned(top: 8, right: 8, child: CloseButton()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReleaseNameLayout extends StatelessWidget {
  final AnimeReleaseModel animeRelease;

  const _ReleaseNameLayout(this.animeRelease);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          animeRelease.name.main,
          style: textTheme.headlineSmall?.copyWith(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        ),
        if (animeRelease.name.english case final english?)
          Text(
            english,
            style: textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
      ],
    );
  }
}

class _MainLabelsRow extends StatelessWidget {
  final AnimeReleaseModel animeRelease;

  const _MainLabelsRow({required this.animeRelease});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Wrap(
      spacing: 8,
      children: [
        if (animeRelease.isOngoing)
          const Chip(label: Text('Онгоинг'))
        else if (animeRelease.isInProduction)
          const Chip(label: Text('В озвучке')),
        Tooltip(
          message: animeRelease.ageRating.description,
          child: Chip(
            avatar: const Icon(Icons.shield_rounded),
            label: Text(animeRelease.ageRating.label),
            backgroundColor: theme.colorScheme.errorContainer,
            shape: context.resolver.chipShape,
            side: BorderSide.none,
            iconTheme: IconThemeData(
              color: theme.colorScheme.onErrorContainer,
              size: 18,
            ),
            labelStyle: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onErrorContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (animeRelease.isOngoing || animeRelease.isInProduction)
          Chip(
            avatar: const Icon(Icons.calendar_today_rounded),
            label: Text(animeRelease.publishDay.description),
            backgroundColor: theme.colorScheme.onSurface,
            shape: context.resolver.chipShape,
            side: BorderSide.none,
            iconTheme: IconThemeData(
              color: theme.colorScheme.surface,
              size: 18,
            ),
            labelStyle: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.surface,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }
}

class _InfoCardsGrid extends StatelessWidget {
  final AnimeReleaseModel animeRelease;

  const _InfoCardsGrid({required this.animeRelease});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: [
      _InfoRow(label: 'Тип', value: animeRelease.type.description ?? '—'),
      _InfoRow(label: 'Сезон', value: animeRelease.season.description ?? '—'),
      if (animeRelease.genres case final genres? when genres.isNotEmpty)
        Wrap(
          spacing: 8,
          children: [
            for (final genre in genres)
              ActionChip(
                onPressed: () => _openGenre(context, genre.id),
                label: Text(genre.name),
              ),
          ],
        ),
      _InfoRow(label: 'Год выхода', value: animeRelease.year.toString()),
      if (_duration case final duration?)
        _InfoRow(label: 'Длительность серии', value: duration),
      _InfoRow(label: 'Вышло эпизодов', value: _count),
      _InfoRow(
        label: 'Время просмотра',
        value: _watchDuration,
      ),
    ],
  );

  String get _count {
    final available = animeRelease.episodes?.length;
    final total = animeRelease.episodesTotal;
    if (available == null) return '—';
    return total != null && total > available
        ? '$available из $total'
        : '$available';
  }

  String? get _duration {
    if (animeRelease.averageDurationOfEpisode != null) {
      return animeRelease.averageDurationLabel;
    }
    final durations = animeRelease.episodes
        ?.map((e) => e.duration)
        .where((seconds) => seconds > 0);
    if (durations == null || durations.isEmpty) return null;
    final minutes = (durations.average / 60).round();
    return minutes == 0 ? 'Меньше минуты' : '≈ $minutes мин.';
  }

  String get _watchDuration {
    final seconds = animeRelease.episodes?.map((e) => e.duration).sum;
    if (seconds == null || seconds == 0) {
      return animeRelease.totalWatchTimeLabel;
    }

    final minutes = seconds ~/ 60;
    if (minutes == 0) return 'Меньше минуты';
    if (minutes < 60) return '$minutes мин.';
    return '${minutes ~/ 60} ч. ${minutes % 60} мин.';
  }

  void _openGenre(BuildContext context, int genreId) =>
      ReleasesScope.navigationInteractorOf(
        context,
        listen: false,
      ).openGenre(genreId);
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Text.rich(
      TextSpan(
        text: '$label: ',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w500,
        ),
        children: [
          TextSpan(
            text: value,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _DescriptionLayout extends StatelessWidget {
  final String? description;

  const _DescriptionLayout(this.description);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final value = description;
    if (value == null) {
      return const SizedBox.shrink();
    }

    return Text(
      value,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurface,
        height: 1.5,
      ),
      textAlign: TextAlign.justify,
    );
  }
}
