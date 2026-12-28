import 'dart:async';

import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/history/domain/playback_history.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library.dart';
import 'package:material_ui/material_ui.dart';

/// The same snapshot serves every release, filter and page in an account
/// list. It is requested lazily once the list has at least one episode.
class LibraryProgressScope extends StatefulWidget {
  final Widget child;
  const LibraryProgressScope({required this.child, super.key});

  @override
  State<LibraryProgressScope> createState() => _LibraryProgressScopeState();
}

class _LibraryProgressScopeState extends State<LibraryProgressScope> {
  late final _history = AuthScope.containerOf(
    context,
    listen: false,
  ).historyFactory.create();
  Set<String>? _watched;
  Set<int> _pending = const {};
  bool _covered = false;
  bool _started = false;
  bool _failed = false;
  int _revision = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final covered = !TickerMode.valuesOf(context).enabled;
    if (_covered && !covered && _started) {
      unawaited(_read());
    }
    _covered = covered;
  }

  void _start() {
    if (_started) return;
    _started = true;
    unawaited(_read());
  }

  Future<void> _read() async {
    final revision = ++_revision;
    _failed = false;
    _watched = null;
    try {
      final result = await _history.watchedEpisodeIds();
      if (!mounted || revision != _revision) return;
      setState(() => _watched = result);
    } on Exception {
      if (!mounted || revision != _revision) return;
      setState(() => _failed = true);
    }
  }

  void _retry() {
    setState(() => _failed = false);
    unawaited(_read());
  }

  Future<void> _apply(LibraryItem item, bool watched) async {
    final snapshot = _watched;
    if (snapshot == null || _pending.contains(item.id)) return;
    final targets = item.episodes
        .where((e) => snapshot.contains(e.id) != watched)
        .toList();
    if (targets.isEmpty) return;
    final revision = _revision;
    setState(() => _pending = {..._pending, item.id});
    try {
      if (watched) {
        final now = DateTime.now().toUtc();
        await _history.save([
          for (final episode in targets)
            PlaybackEntry(
              episodeId: episode.id,
              releaseAlias: item.alias ?? item.id.toString(),
              releaseName: item.title,
              ordinal: episode.ordinal,
              position: episode.duration > const Duration(seconds: 1)
                  ? episode.duration - const Duration(seconds: 1)
                  : Duration.zero,
              duration: episode.duration,
              completed: true,
              updatedAt: now,
            ),
        ]);
      } else {
        // Preserve the saved positions of episodes that are still in progress.
        await _history.remove(targets.map((episode) => episode.id));
      }
      if (!mounted || revision != _revision) return;
      final updated = {...?_watched};
      final ids = targets.map((episode) => episode.id);
      if (watched) {
        updated.addAll(ids);
      } else {
        updated.removeAll(ids);
      }
      setState(() => _watched = updated);
    } on Exception {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось изменить отметки просмотра')),
      );
      // A large release can span multiple batches. Reload any partial success.
      if (targets.length > 1000 && revision == _revision) {
        await _read();
      }
    } finally {
      if (mounted) setState(() => _pending = {..._pending}..remove(item.id));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (_failed)
        TextButton.icon(
          onPressed: _retry,
          icon: const Icon(Icons.refresh),
          label: const Text('Не удалось загрузить отметки. Повторить'),
        ),
      Flexible(
        child: _ProgressData(
          watched: _watched,
          failed: _failed,
          pending: _pending,
          start: _start,
          apply: _apply,
          child: widget.child,
        ),
      ),
    ],
  );
}

class _ProgressData extends InheritedWidget {
  final Set<String>? watched;
  final Set<int> pending;
  final bool failed;
  final VoidCallback start;
  final Future<void> Function(LibraryItem item, bool watched) apply;
  const _ProgressData({
    required this.watched,
    required this.pending,
    required this.failed,
    required this.start,
    required this.apply,
    required super.child,
  });

  @override
  bool updateShouldNotify(_ProgressData oldWidget) =>
      watched != oldWidget.watched ||
      pending != oldWidget.pending ||
      failed != oldWidget.failed;
}

/// The site counts only the tail after the latest watched episode as fresh.
/// An earlier gap in viewing order is not a new episode.
({int watched, int fresh}) libraryProgress(LibraryItem item, Set<String> ids) {
  final episodes = item.episodes;
  final watched = episodes.where((episode) => ids.contains(episode.id)).length;
  final total = item.episodesTotal;
  if (!item.isOngoing ||
      watched == 0 ||
      (total != null && episodes.length >= total)) {
    return (watched: watched, fresh: 0);
  }
  final last = episodes.lastIndexWhere((episode) => ids.contains(episode.id));
  return (watched: watched, fresh: episodes.length - last - 1);
}

class LibraryProgress extends StatefulWidget {
  final LibraryItem item;
  final bool allowChanges;
  const LibraryProgress({
    required this.item,
    required this.allowChanges,
    super.key,
  });

  @override
  State<LibraryProgress> createState() => _LibraryProgressState();
}

class _LibraryProgressState extends State<LibraryProgress> {
  _ProgressData? _scope;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scope = context.dependOnInheritedWidgetOfExactType<_ProgressData>();
    if (widget.item.episodes.isNotEmpty) _scope?.start();
  }

  @override
  void didUpdateWidget(LibraryProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.episodes.isEmpty && widget.item.episodes.isNotEmpty) {
      _scope?.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final allowChanges = widget.allowChanges;
    final released = item.episodes.length;
    if (released == 0) return const SizedBox.shrink();
    final scope = _scope;
    if (scope == null || scope.failed) return const SizedBox.shrink();
    final ids = scope.watched;
    if (ids == null) return const LinearProgressIndicator();
    final counts = libraryProgress(item, ids);
    final watched = counts.watched;
    final total = item.episodesTotal;
    if (!allowChanges && watched == 0) return const SizedBox.shrink();
    final singular = released % 10 == 1 && released % 100 != 11;
    final label = allowChanges
        ? '$watched из $released ${singular ? 'вышедшей' : 'вышедших'}'
        : 'Просмотрено $watched из $released';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                children: [
                  Text(label),
                  if (allowChanges && total != null && total > released)
                    Text('Всего $total'),
                  if (counts.fresh > 0)
                    Text(
                      _freshLabel(counts.fresh),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
            if (allowChanges)
              if (scope.pending.contains(item.id))
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                PopupMenuButton<bool>(
                  tooltip: 'Отметки просмотра',
                  icon: const Icon(Icons.playlist_add_check),
                  onSelected: (value) => _confirm(context, scope, value),
                  itemBuilder: (_) => [
                    if (watched < released)
                      const PopupMenuItem(
                        value: true,
                        child: Text('Отметить все эпизоды просмотренными'),
                      ),
                    if (watched > 0)
                      const PopupMenuItem(
                        value: false,
                        child: Text('Снять все отметки о просмотре'),
                      ),
                  ],
                ),
          ],
        ),
        LinearProgressIndicator(
          semanticsLabel: 'Просмотрено эпизодов',
          value: watched / released,
        ),
      ],
    );
  }

  String _freshLabel(int count) {
    final word = switch (count % 100) {
      >= 11 && <= 14 => 'новых',
      _ => switch (count % 10) {
        1 => 'новая',
        >= 2 && <= 4 => 'новые',
        _ => 'новых',
      },
    };
    return '$count $word';
  }

  Future<void> _confirm(
    BuildContext context,
    _ProgressData scope,
    bool watched,
  ) async {
    final item = widget.item;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          watched
              ? 'Отметить все эпизоды просмотренными?'
              : 'Снять все отметки о просмотре?',
        ),
        content: Text(item.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(watched ? 'Отметить' : 'Снять отметки'),
          ),
        ],
      ),
    );
    if (!context.mounted || confirmed != true || widget.item.id != item.id) {
      return;
    }
    await scope.apply(item, watched);
  }
}
