import 'dart:async';

import 'package:aniliberty_multiplatform/src/common/widget/first_page.dart';
import 'package:aniliberty_multiplatform/src/common/widget/previous_pages.dart';
import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/release/domain/domain.dart';
import 'package:aniliberty_multiplatform/src/features/release/router/release_route.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/common/common.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/scope/scope.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/widget_model/widget_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_state_flutter/yx_state_flutter.dart';

class ReleasesLatestAllScreen extends StatelessWidget {
  final int initialPage;

  const ReleasesLatestAllScreen({this.initialPage = 1, super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Новые эпизоды')),
    body: _Archive(initialPage: initialPage, key: ValueKey(initialPage)),
  );
}

/// A deep link owns a separate range. It must not replace the ordinary
/// first-page cache when opened from another tab or restored from history.
class _Archive extends StatefulWidget {
  final int initialPage;

  const _Archive({required this.initialPage, required super.key});

  @override
  State<_Archive> createState() => _ArchiveState();
}

class _ArchiveState extends State<_Archive> {
  late final ReleasesSM _manager;
  late final IReleasesLatestAllWM _actions;

  @override
  void initState() {
    super.initState();
    final scope = ReleasesScope.containerOf(context, listen: false);
    if (widget.initialPage == 1) {
      _manager = scope.releasesLatestAllSM;
      _actions = scope.releasesLatestAllWM;
    } else {
      _manager = ReleasesSM(
        repository: scope.releaseRepository,
        initialPage: widget.initialPage,
      );
      _actions = ReleasesLatestAllWM(releasesSM: _manager);
    }
    _actions.read();
  }

  @override
  void dispose() {
    if (widget.initialPage != 1) unawaited(_manager.close());
    super.dispose();
  }

  void _first() =>
      goToFirstPage(context, const ReleaseRoute().releaseLatestAll);

  @override
  Widget build(BuildContext context) => StateBuilder<ReleasesState>(
    stateReadable: _manager,
    builder: (context, state, _) => Column(
      children: [
        if (!state.isSuccess)
          PreviousPages(firstPage: widget.initialPage, onFirst: _first),
        Expanded(
          child: state.map<Widget>(
            idle: (_) => const ProgressLayout(),
            progress: (_) => const ProgressLayout(),
            success: (success) => _SuccessLayout(
              success.releases,
              navigation: PreviousPages(
                firstPage: success.firstPage,
                onFirst: _first,
                onPrevious: success.releases.releases.isEmpty
                    ? null
                    : _actions.readPrevious,
                loading: success.loadingMore && success.requestingPrevious,
                failed: success.failedToLoadMore && success.requestingPrevious,
                busy: success.loadingMore,
              ),
              showMore: success.pagination?.isEndOfPage == false,
              emptyMessage: success.firstPage > 1
                  ? 'На этой странице нет новых эпизодов'
                  : 'Новых эпизодов пока нет',
              loading: success.loadingMore && !success.requestingPrevious,
              failed: success.failedToLoadMore && !success.requestingPrevious,
              onLoadMore: success.loadingMore ? null : _actions.readMore,
            ),
            error: (_) => ErrorLayout(onTap: _actions.read),
          ),
        ),
      ],
    ),
  );
}

class _SuccessLayout extends StatelessWidget {
  final AnimeReleasesModel animeReleases;

  final bool showMore;
  final bool loading;
  final bool failed;
  final String emptyMessage;
  final VoidCallback? onLoadMore;
  final PreviousPages navigation;

  const _SuccessLayout(
    this.animeReleases, {
    required this.navigation,
    required this.emptyMessage,
    required this.showMore,
    required this.loading,
    required this.failed,
    required this.onLoadMore,
  });

  @override
  Widget build(BuildContext context) => CustomScrollView(
    scrollCacheExtent: const ScrollCacheExtent.pixels(1000),
    slivers: [
      SliverToBoxAdapter(child: navigation),
      SliverPadding(
        padding: context.spacingH,
        sliver: SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 200,
            childAspectRatio: 9 / 16,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
          ),
          itemBuilder: (context, index) {
            final value = animeReleases.releases.elementAtOrNull(index);
            if (value == null) return null;
            return ReleaseGridItem(
              key: ValueKey(value.alias),
              animeRelease: value,
            );
          },
          itemCount: animeReleases.releases.length,
        ),
      ),
      SliverPadding(
        padding: context.spacingAll.copyWith(top: 16),
        sliver: SliverToBoxAdapter(
          child: Center(
            child: switch (showMore) {
              true when loading => const CircularProgressIndicator(),
              true => OutlinedButton(
                onPressed: onLoadMore,
                child: Text(
                  failed ? 'Не удалось загрузить. Повторить' : 'Показать ещё',
                ),
              ),
              false when animeReleases.releases.isEmpty => Text(emptyMessage),
              false => const SizedBox.shrink(),
            },
          ),
        ),
      ),
    ],
  );
}
