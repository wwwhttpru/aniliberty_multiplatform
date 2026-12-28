import 'dart:async';

import 'package:aniliberty_multiplatform/src/common/widget/first_page.dart';
import 'package:aniliberty_multiplatform/src/common/widget/open_external_link.dart';
import 'package:aniliberty_multiplatform/src/common/widget/previous_pages.dart';
import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/app/app.dart';
import 'package:aniliberty_multiplatform/src/features/release/router/release_route.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/scope/releases_scope.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/domain/torrent_links.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/domain/torrent_list_sm.dart';
import 'package:aniliberty_multiplatform/src/features/torrents/widget/torrent_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yx_state_flutter/yx_state_flutter.dart';

/// Full archive, opened from the feed or More.
class TorrentsScreen extends StatelessWidget {
  final int initialPage;

  const TorrentsScreen({this.initialPage = 1, super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Торренты')),
    body: CustomScrollView(
      key: ValueKey(initialPage),
      slivers: [
        SliverPadding(
          padding: context.spacingAllOrSa.copyWith(top: 0),
          sliver: TorrentListSliver(initialPage: initialPage),
        ),
      ],
    ),
  );
}

/// A full archive, the latest four entries or one release's distributions.
class TorrentListSliver extends StatefulWidget {
  final int? releaseId;
  final bool preview;
  final int initialPage;

  const TorrentListSliver({
    this.releaseId,
    this.preview = false,
    this.initialPage = 1,
    super.key,
  }) : assert(!preview || releaseId == null),
       assert(initialPage == 1 || (!preview && releaseId == null));

  @override
  State<TorrentListSliver> createState() => _TorrentListSliverState();
}

class _TorrentListSliverState extends State<TorrentListSliver> {
  late final TorrentListSM _manager;

  @override
  void initState() {
    super.initState();
    final scope = ReleasesScope.containerOf(context, listen: false);
    _manager = TorrentListSM(
      repository: scope.torrentRepository,
      releaseId: widget.releaseId,
      initialPage: widget.initialPage,
      limit: widget.preview ? 4 : 20,
    );
    _load();
  }

  @override
  void dispose() {
    unawaited(_manager.close());
    super.dispose();
  }

  void _load() => unawaited(_manager.load());

  void _loadPrevious() => unawaited(_manager.load(previous: true));

  void _first() => goToFirstPage(context, const ReleaseRoute().torrents);

  void _openArchive() => ReleasesScope.navigationInteractorOf(
    context,
    listen: false,
  ).openTorrents();

  @override
  Widget build(BuildContext context) {
    final links = TorrentLinks(AppScope.configOf(context).urlConfig.anilibria);
    return StateBuilder<TorrentState>(
      stateReadable: _manager,
      builder: (context, state, _) => SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: _Header(
              rss: links.rss(releaseId: widget.releaseId),
              onOpen: widget.preview ? _openArchive : null,
            ),
          ),
          if (state.firstPage > 1)
            SliverToBoxAdapter(
              child: PreviousPages(
                firstPage: state.firstPage,
                onFirst: _first,
                onPrevious: state.items.isEmpty ? null : _loadPrevious,
                loading:
                    state.requestingPrevious &&
                    state.status == TorrentStatus.loading,
                failed:
                    state.requestingPrevious &&
                    state.status == TorrentStatus.error,
                busy: state.status == TorrentStatus.loading,
              ),
            ),
          SliverList.builder(
            itemCount: state.items.length,
            itemBuilder: (context, index) {
              final torrent = state.items.elementAtOrNull(index);
              if (torrent == null) return null;
              return TorrentCard(
                key: ValueKey(torrent.id),
                torrent: torrent,
                links: links,
                showRelease: widget.releaseId == null,
              );
            },
          ),
          SliverToBoxAdapter(
            child: Center(
              child: switch (state.requestingPrevious
                  ? TorrentStatus.loaded
                  : state.status) {
                TorrentStatus.loading => const Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                ),
                TorrentStatus.error => TextButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Не удалось загрузить. Повторить'),
                ),
                TorrentStatus.loaded when state.items.isEmpty => Text(
                  state.firstPage > 1
                      ? 'На этой странице нет раздач'
                      : 'Раздач пока нет',
                ),
                TorrentStatus.loaded
                    when !widget.preview && state.nextPage != null =>
                  OutlinedButton(
                    onPressed: state.status == TorrentStatus.loading
                        ? null
                        : _load,
                    child: const Text('Показать ещё'),
                  ),
                TorrentStatus.loaded => const SizedBox.shrink(),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final Uri rss;
  final VoidCallback? onOpen;

  const _Header({required this.rss, required this.onOpen});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (onOpen case final open?)
          TextButton.icon(
            onPressed: open,
            label: const Text('Все торренты'),
            icon: const Icon(Icons.chevron_right),
            iconAlignment: IconAlignment.end,
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton.icon(
              onPressed: () => _openRss(context),
              label: const Text('RSS'),
              icon: const Icon(Icons.rss_feed),
            ),
            CopyLinkButton(uri: rss, tooltip: 'Скопировать RSS'),
          ],
        ),
      ],
    ),
  );

  void _openRss(BuildContext context) =>
      unawaited(openExternalLink(context, rss));
}
