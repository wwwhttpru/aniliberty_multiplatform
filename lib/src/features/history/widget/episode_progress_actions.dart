import 'dart:async';

import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/history/domain/playback_history.dart';
import 'package:aniliberty_multiplatform/src/features/queue/domain/episode_queue.dart';
import 'package:aniliberty_multiplatform/src/features/queue/widget/queue_scope.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:aniliberty_multiplatform/src/features/video_player/domain/entity/episode.dart';
import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';

/// Shares one timecode request between the header, dialog and list rows.
class ReleaseProgress extends StatelessWidget {
  final AnimeReleaseModel release;
  final Widget child;
  const ReleaseProgress({
    required this.release,
    required this.child,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    if (release.episodes?.isNotEmpty != true) {
      return child;
    }
    return AuthStateBuilder(
      builder: (context, state, _) => _ProgressSession(
        key: ValueKey((release.id, state.isAuthenticated)),
        release: release,
        child: child,
      ),
    );
  }
}

class _ProgressSession extends StatefulWidget {
  final AnimeReleaseModel release;
  final Widget child;
  const _ProgressSession({
    required this.release,
    required this.child,
    super.key,
  });

  @override
  State<_ProgressSession> createState() => _ProgressSessionState();
}

class _ProgressSessionState extends State<_ProgressSession> {
  late final HistorySession _history;
  Map<String, EpisodeProgress>? _progress;
  bool _busy = false;
  bool _covered = false;
  bool _editing = false;
  int _revision = 0;

  List<AnimeReleaseEpisodeModel> get _episodes =>
      (widget.release.episodes ?? const <AnimeReleaseEpisodeModel>[])
          .sortedBy<num>((e) => e.sortOrder);

  @override
  void initState() {
    super.initState();
    _history = AuthScope.containerOf(
      context,
      listen: false,
    ).historyFactory.create();
    unawaited(_read());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final covered = ModalRoute.isCurrentOf(context) == false;
    if (_covered && !covered && !_editing) {
      unawaited(_read());
    }
    _covered = covered;
  }

  Future<void> _read() async {
    final revision = ++_revision;
    setState(() => _busy = true);
    try {
      final progress = await _history.progress(widget.release.alias);
      if (mounted && revision == _revision) _progress = progress;
    } on Exception {
      if (mounted && revision == _revision) _progress = null;
    } finally {
      if (mounted && revision == _revision) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => _ProgressScope(
    release: widget.release,
    busy: _busy,
    progress: _progress,
    edit: _edit,
    retry: _read,
    change: _changeOne,
    child: widget.child,
  );

  void _changeOne(AnimeReleaseEpisodeModel episode, bool watched) {
    if (_busy || _editing) return;
    unawaited(_apply([episode], watched: watched));
  }

  Future<void> _edit() async {
    final progress = _progress;
    if (progress == null) return;
    final episodes = _episodes;
    _editing = true;
    final change =
        await showDialog<
          ({bool watched, List<AnimeReleaseEpisodeModel> items})
        >(
          context: context,
          builder: (context) =>
              _ProgressDialog(episodes: episodes, progress: progress),
        );
    if (!mounted || change == null) {
      _editing = false;
      return;
    }
    await _apply(change.items, watched: change.watched);
  }

  Future<void> _apply(
    List<AnimeReleaseEpisodeModel> items, {
    required bool watched,
  }) async {
    _editing = true;
    ++_revision;
    setState(() => _busy = true);
    try {
      if (watched) {
        await _history.save(items.map(_completed));
      } else {
        await _history.remove(items.map((e) => e.id));
      }
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось изменить историю')),
        );
      }
    } finally {
      if (mounted) await _read();
      _editing = false;
    }
  }

  PlaybackEntry _completed(AnimeReleaseEpisodeModel episode) => PlaybackEntry(
    episodeId: episode.id,
    releaseAlias: widget.release.alias,
    releaseName: widget.release.name.main,
    ordinal: episode.ordinal,
    position: Duration(seconds: episode.duration),
    duration: Duration(seconds: episode.duration),
    completed: true,
    updatedAt: DateTime.now().toUtc(),
  );
}

class _ProgressScope extends InheritedWidget {
  final AnimeReleaseModel release;
  final Map<String, EpisodeProgress>? progress;
  final bool busy;
  final VoidCallback edit;
  final VoidCallback retry;
  final void Function(AnimeReleaseEpisodeModel, bool) change;

  const _ProgressScope({
    required this.release,
    required this.progress,
    required this.busy,
    required this.edit,
    required this.retry,
    required this.change,
    required super.child,
  });

  static _ProgressScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ProgressScope>();

  @override
  bool updateShouldNotify(_ProgressScope oldWidget) =>
      release != oldWidget.release ||
      progress != oldWidget.progress ||
      busy != oldWidget.busy;
}

enum _EpisodeAction { watched, forget, add, remove, play, retry }

class EpisodeMarkButton extends StatelessWidget {
  final AnimeReleaseEpisodeModel episode;
  const EpisodeMarkButton({required this.episode, super.key});

  @override
  Widget build(BuildContext context) {
    final scope = _ProgressScope.maybeOf(context);
    if (scope == null) return const SizedBox.shrink();
    final player = QueueScope.maybeOf(context);
    final queue = player?.queue;
    final canMark = !scope.busy && scope.progress != null;
    if (!canMark && queue == null) {
      return const SizedBox.shrink();
    }
    final mark = scope.progress?[episode.id];
    final watched = mark?.completed ?? false;
    return PopupMenuButton<_EpisodeAction>(
      tooltip: watched ? 'Просмотрено' : 'Действия с эпизодом',
      icon: Icon(watched ? Icons.check_circle_outline : Icons.more_vert),
      onSelected: (value) {
        switch (value) {
          case _EpisodeAction.watched:
          case _EpisodeAction.forget:
            scope.change(episode, value == _EpisodeAction.watched);
          case _EpisodeAction.add:
            queue?.add(
              QueuedEpisode(
                id: episode.id,
                releaseName: scope.release.name.main,
                number: formatOrdinal(episode.ordinal),
                name: episode.name,
                duration: episode.duration,
                preview: episode.preview.optimized.thumbnail,
              ),
            );
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Эпизод добавлен в очередь')),
            );
          case _EpisodeAction.remove:
            queue?.remove(episode.id);
          case _EpisodeAction.play:
            player?.onPlay(episode.id);
          case _EpisodeAction.retry:
            if (queue != null) unawaited(queue.load());
        }
      },
      itemBuilder: (_) => [
        if (queue != null && !queue.available)
          const PopupMenuItem(
            value: _EpisodeAction.retry,
            child: Text('Повторить загрузку очереди'),
          )
        else if (queue != null && queue.contains(episode.id)) ...[
          const PopupMenuItem(
            value: _EpisodeAction.play,
            child: Text('Смотреть в очереди'),
          ),
          const PopupMenuItem(
            value: _EpisodeAction.remove,
            child: Text('Убрать из очереди'),
          ),
        ] else if (queue != null)
          const PopupMenuItem(
            value: _EpisodeAction.add,
            child: Text('Добавить в очередь'),
          ),
        if (canMark && !watched)
          const PopupMenuItem(
            value: _EpisodeAction.watched,
            child: Text('Отметить просмотренной'),
          ),
        if (canMark && mark != null)
          const PopupMenuItem(
            value: _EpisodeAction.forget,
            child: Text('Убрать из истории'),
          ),
      ],
    );
  }
}

class EpisodeProgressActions extends StatelessWidget {
  final AnimeReleaseModel release;
  const EpisodeProgressActions({required this.release, super.key});

  @override
  Widget build(BuildContext context) {
    final scope = _ProgressScope.maybeOf(context);
    if (scope == null) return const SizedBox.shrink();
    final progress = scope.progress;
    if (progress == null) {
      if (scope.busy) return const LinearProgressIndicator();
      return TextButton.icon(
        onPressed: scope.retry,
        icon: const Icon(Icons.refresh),
        label: const Text('Загрузить отметки просмотра'),
      );
    }
    final episodes = (release.episodes ?? const <AnimeReleaseEpisodeModel>[])
        .sortedBy<num>((e) => e.sortOrder);
    final watched = episodes
        .where((e) => progress[e.id]?.completed ?? false)
        .length;
    final started = episodes.lastWhereOrNull(
      (e) => progress[e.id]?.completed == false,
    );
    final next =
        started ??
        episodes.firstWhereOrNull((e) => !progress.containsKey(e.id));
    final available = !release.isBlockedByGeo && !release.isBlockedByCopyrights;
    return Wrap(
      spacing: 8,
      children: [
        if (next != null && available && progress.isNotEmpty)
          FilledButton.tonalIcon(
            onPressed: () => _play(context, next.id),
            icon: const Icon(Icons.play_arrow),
            label: Text('Продолжить · серия ${formatOrdinal(next.ordinal)}'),
          ),
        TextButton.icon(
          onPressed: scope.busy ? null : scope.edit,
          icon: const Icon(Icons.checklist),
          label: Text('Просмотрено $watched из ${episodes.length}'),
        ),
      ],
    );
  }

  void _play(BuildContext context, String id) =>
      ReleasesScope.navigationInteractorOf(
        context,
        listen: false,
      ).openEpisode(id);
}

class _ProgressDialog extends StatelessWidget {
  final List<AnimeReleaseEpisodeModel> episodes;
  final Map<String, EpisodeProgress> progress;

  const _ProgressDialog({required this.episodes, required this.progress});

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('История просмотра'),
    content: SizedBox(
      width: 420,
      child: ListView.builder(
        shrinkWrap: true,
        itemCount: episodes.length,
        itemBuilder: (context, index) {
          final item = episodes.elementAtOrNull(index);
          if (item == null) return const SizedBox.shrink();
          final state = progress[item.id];
          return ListTile(
            title: Text('Серия ${formatOrdinal(item.ordinal)}'),
            subtitle: state == null
                ? null
                : Text(
                    state.completed
                        ? 'Просмотрено'
                        : 'Остановились на ${state.position.inMinutes} мин',
                  ),
            trailing: Wrap(
              children: [
                if (state == null || !state.completed)
                  IconButton(
                    tooltip: 'Отметить просмотренной',
                    icon: const Icon(Icons.done),
                    onPressed: () =>
                        Navigator.pop(context, (watched: true, items: [item])),
                  ),
                if (state != null)
                  IconButton(
                    tooltip: 'Убрать из истории',
                    icon: const Icon(Icons.clear),
                    onPressed: () =>
                        Navigator.pop(context, (watched: false, items: [item])),
                  ),
              ],
            ),
          );
        },
      ),
    ),
    actions: [
      if (progress.isNotEmpty)
        TextButton(
          onPressed: () =>
              Navigator.pop(context, (watched: false, items: episodes)),
          child: const Text('Убрать все из истории'),
        ),
      TextButton(
        onPressed: () =>
            Navigator.pop(context, (watched: true, items: episodes)),
        child: const Text('Отметить все просмотренными'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Закрыть'),
      ),
    ],
  );
}
