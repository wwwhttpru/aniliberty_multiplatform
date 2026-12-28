import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/history/widget/episode_progress_actions.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/release/episode_list.dart';
import 'package:aniliberty_multiplatform/src/features/release/widget/scope/scope.dart';
import 'package:material_ui/material_ui.dart';

/// Searchable, reversible episode list with unavailable episodes disabled.
class ReleaseEpisodesLayout extends StatefulWidget {
  final AnimeReleaseModel releaseModel;

  const ReleaseEpisodesLayout({required this.releaseModel, super.key});

  @override
  State<ReleaseEpisodesLayout> createState() => _ReleaseEpisodesLayoutState();
}

class _ReleaseEpisodesLayoutState extends State<ReleaseEpisodesLayout> {
  String _query = '';
  bool _newestFirst = false;
  bool _collapsed = false;

  void _onQuery(String text) => setState(() {
    _query = text;
    _collapsed = false;
  });
  void _toggle() => setState(() => _collapsed = !_collapsed);
  void _reverse() => setState(() => _newestFirst = !_newestFirst);

  @override
  Widget build(BuildContext context) {
    final release = widget.releaseModel;
    final restriction = releaseRestriction(release);
    if (restriction != null) {
      return SliverToBoxAdapter(child: Text(restriction));
    }
    final episodes = release.episodes;
    if (episodes == null) {
      return const SliverToBoxAdapter(
        child: Text('Список эпизодов недоступен'),
      );
    }
    final rows = episodeRows(
      episodes: episodes,
      total: release.episodesTotal,
      query: _query,
      newestFirst: _newestFirst,
    );
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Найти эпизод',
                  ),
                  onChanged: _onQuery,
                ),
              ),
              IconButton(
                tooltip: _collapsed
                    ? 'Развернуть список серий'
                    : 'Свернуть список серий',
                onPressed: _toggle,
                icon: Icon(_collapsed ? Icons.expand_more : Icons.expand_less),
              ),
              IconButton(
                tooltip: _newestFirst ? 'Сначала первые' : 'Сначала последние',
                onPressed: _reverse,
                icon: Icon(
                  _newestFirst ? Icons.arrow_upward : Icons.arrow_downward,
                ),
              ),
            ],
          ),
        ),
        if (!_collapsed && rows.isEmpty)
          SliverToBoxAdapter(
            child: ListTile(
              leading: const Icon(Icons.movie_outlined),
              title: Text(
                _query.trim().isEmpty
                    ? 'Эпизодов пока нет'
                    : 'Эпизоды не найдены',
              ),
            ),
          ),
        if (!_collapsed)
          SliverList.separated(
            itemCount: rows.length,
            itemBuilder: (context, index) {
              final row = rows.elementAtOrNull(index);
              if (row == null) return null;
              final episode = row.episode;
              if (episode == null) {
                return ListTile(
                  enabled: false,
                  leading: const Icon(Icons.schedule),
                  title: Text('Эпизод ${row.number}'),
                  subtitle: const Text('Ещё не вышел'),
                );
              }
              return _EpisodeListItem(
                key: ValueKey(episode.id),
                number: row.number,
                episode: episode,
              );
            },
            separatorBuilder: (context, index) => const Divider(),
          ),
      ],
    );
  }
}

class _EpisodeListItem extends StatelessWidget {
  final String number;
  final AnimeReleaseEpisodeModel episode;

  const _EpisodeListItem({
    required this.number,
    required this.episode,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final name = episode.name;
    final details = [
      ?episode.nameEnglish,
      if (episode.duration > 0) '${(episode.duration / 60).ceil()} мин.',
    ];

    return ListTile(
      contentPadding: const EdgeInsets.all(8),
      leading: ClipRRect(
        borderRadius: context.resolver.splashBorderRadius,
        child: SizedBox.square(
          dimension: 48,
          child: StorageNetworkImage(
            src: episode.preview.optimized.src,
            thumbnail: episode.preview.optimized.thumbnail,
          ),
        ),
      ),
      title: Text(name == null ? 'Эпизод $number' : '$number · $name'),
      subtitle: details.isEmpty ? null : Text(details.join(' · ')),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.play_circle_outline),
          EpisodeMarkButton(episode: episode),
        ],
      ),
      onTap: () => _open(context),
    );
  }

  void _open(BuildContext context) =>
      ReleaseScope.releaseWMOf(context, listen: false).openEpisode(episode.id);
}
