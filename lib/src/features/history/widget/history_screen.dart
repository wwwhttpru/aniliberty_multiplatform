import 'dart:async';

import 'package:aniliberty_multiplatform/src/common/site_page.dart';
import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/app/app.dart';
import 'package:aniliberty_multiplatform/src/features/app/router/site_link.dart';
import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/history/domain/playback_history.dart';
import 'package:aniliberty_multiplatform/src/features/more/router/more_route.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Uses a fresh session whenever the viewer signs in or out.
class HistoryScreen extends StatelessWidget {
  final Map<String, String> arguments;
  const HistoryScreen({this.arguments = const {}, super.key});

  @override
  Widget build(BuildContext context) => AuthStateBuilder(
    builder: (context, state, _) => _HistoryView(
      key: ValueKey(state.isAuthenticated),
      guest: !state.isAuthenticated,
      arguments: arguments,
    ),
  );
}

class _HistoryView extends StatefulWidget {
  final bool guest;
  final Map<String, String> arguments;
  const _HistoryView({required this.guest, required this.arguments, super.key});

  @override
  State<_HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends State<_HistoryView> {
  late final HistorySession _history;
  HistoryPeriod? _period;
  bool? _watched;
  int _page = 1;
  late Future<HistoryPage> _result;
  late Future<List<PlaybackEntry>> _continue;
  bool _covered = false;
  final _pending = <String>{};

  bool get _hasFilters => _period != null || _watched != null;

  Map<String, String> get _arguments => {
    if (_page > 1) 'page': '$_page',
    if (_period case final period?) 'period': period.name,
    if (_watched case final watched?)
      'status': watched ? 'watched' : 'unwatched',
  };

  @override
  void initState() {
    super.initState();
    _history = AuthScope.containerOf(
      context,
      listen: false,
    ).historyFactory.create();
    _readArguments();
    _refresh();
  }

  @override
  void didUpdateWidget(_HistoryView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!mapEquals(oldWidget.arguments, widget.arguments) &&
        !mapEquals(_arguments, widget.arguments)) {
      _readArguments();
      _result = _load();
    }
  }

  void _readArguments() {
    _page = sitePage(widget.arguments);
    _period = HistoryPeriod.values
        .where((item) => item.name == widget.arguments['period'])
        .firstOrNull;
    _watched = switch (widget.arguments['status']) {
      'watched' => true,
      'unwatched' => false,
      _ => null,
    };
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A popup menu does not change progress. Refresh on return from a player.
    final covered = !TickerMode.valuesOf(context).enabled;
    if (_covered && !covered) _refresh();
    _covered = covered;
  }

  Future<HistoryPage> _load() =>
      _history.load(page: _page, period: _period, watched: _watched);

  void _refresh() {
    _continue = _history.continueWatching();
    _result = _load();
  }

  void _reload() => setState(_refresh);

  void _retryHistory() => setState(() {
    _result = _load();
  });

  void _retryContinue() => setState(() {
    _continue = _history.continueWatching();
  });

  void _syncRoute() {
    final navigation = AppScope.navigationScopeOf(context, listen: false);
    final route = MoreRoute(moreTab: const AppRoute().moreTab).history;
    navigation.moduleNavigationContainer.navigationController.mutate((root) {
      final current = root.children.lastOrNull;
      if (current?.route == route) current?.setArguments(_arguments);
      return root;
    });
  }

  void _pageChanged(int page) {
    _page = page;
    _retryHistory();
    _syncRoute();
  }

  void _filter(HistoryPeriod? period, bool? watched) {
    _period = period;
    _watched = watched;
    _pageChanged(1);
  }

  Future<void> _change(
    PlaybackEntry entry,
    _Change action, {
    bool isOnlyEntry = false,
  }) async {
    if (!mounted || !_pending.add(entry.episodeId)) return;
    setState(() {});
    final originalPage = _result;
    try {
      switch (action) {
        case _Change.finish:
          await _history.record(
            episodeId: entry.episodeId,
            releaseAlias: entry.releaseAlias,
            releaseName: entry.releaseName,
            ordinal: entry.ordinal,
            position: entry.duration,
            duration: entry.duration,
            completed: true,
          );
        case _Change.remove:
          await _history.removeEntry(entry);
        case _Change.restore:
          await _history.save([entry]);
      }
      if (!mounted) return;
      if (action == _Change.restore) {
        _page = 1;
        _syncRoute();
      } else if (isOnlyEntry &&
          _page > 1 &&
          identical(originalPage, _result) &&
          (action == _Change.remove || _watched == false)) {
        _page--;
        _syncRoute();
      }
      _reload();
      if (action == _Change.remove) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Серия удалена из истории'),
            action: SnackBarAction(
              label: 'Отменить',
              onPressed: () => _change(entry, _Change.restore),
            ),
          ),
        );
      }
    } on Exception {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(action.error)),
      );
    } finally {
      if (mounted) setState(() => _pending.remove(entry.episodeId));
    }
  }

  Widget _menu(PlaybackEntry entry, HistoryPage? page) => _EntryMenu(
    entry: entry,
    busy: _pending.contains(entry.episodeId),
    onChange: (action) => _change(
      entry,
      action,
      isOnlyEntry: page?.entries.singleOrNull?.episodeId == entry.episodeId,
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('История просмотра'),
      actions: [
        IconButton(
          onPressed: _reload,
          icon: const Icon(Icons.refresh),
          tooltip: 'Обновить',
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: SingleChildScrollView(
            key: ValueKey((_page, _period, _watched)),
            padding: context.spacingAll,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.guest)
                  const Text(
                    'Гостевая история хранится только на этом устройстве.',
                  ),
                FutureBuilder<HistoryPage>(
                  future: _result,
                  builder: (context, snapshot) {
                    final loading =
                        snapshot.connectionState != ConnectionState.done;
                    final data = loading ? null : snapshot.data;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ContinueWatching(
                          result: _continue,
                          onRetry: _retryContinue,
                          menu: (entry) => _menu(entry, data),
                          onShowUnwatched: () => _filter(_period, false),
                        ),
                        _Filters(
                          period: _period,
                          watched: _watched,
                          counts: data?.counts ?? const {},
                          onChange: _filter,
                        ),
                        if (loading)
                          const LinearProgressIndicator()
                        else if (data == null)
                          TextButton.icon(
                            onPressed: _retryHistory,
                            icon: const Icon(Icons.refresh),
                            label: const Text(
                              'Не удалось загрузить историю. Повторить',
                            ),
                          )
                        else ...[
                          if (data.entries.isEmpty && !data.hasNext)
                            _EmptyHistory(
                              hasFilters: _hasFilters,
                              hasPrevious: _page > 1,
                              onReset: () => _filter(null, null),
                              onFirst: () => _pageChanged(1),
                            ),
                          for (final (index, entry)
                              in data.entries.indexed) ...[
                            if (index == 0 ||
                                !DateUtils.isSameDay(
                                  data.entries[index - 1].updatedAt.toLocal(),
                                  entry.updatedAt.toLocal(),
                                ))
                              _DayHeading(date: entry.updatedAt.toLocal()),
                            _EntryTile(entry: entry, menu: _menu(entry, data)),
                          ],
                          if (_page > 1 || data.hasNext)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IconButton(
                                  tooltip: 'Предыдущая страница',
                                  icon: const Icon(Icons.chevron_left),
                                  onPressed: _page > 1
                                      ? () => _pageChanged(_page - 1)
                                      : null,
                                ),
                                Text('Страница $_page'),
                                IconButton(
                                  tooltip: 'Следующая страница',
                                  icon: const Icon(Icons.chevron_right),
                                  onPressed: data.hasNext
                                      ? () => _pageChanged(_page + 1)
                                      : null,
                                ),
                              ],
                            ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Independent from the paged history, including when a filter is active.
class _ContinueWatching extends StatelessWidget {
  final Future<List<PlaybackEntry>> result;
  final VoidCallback onRetry;
  final Widget Function(PlaybackEntry) menu;
  final VoidCallback onShowUnwatched;
  const _ContinueWatching({
    required this.result,
    required this.onRetry,
    required this.menu,
    required this.onShowUnwatched,
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<List<PlaybackEntry>>(
    future: result,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator();
      }
      if (snapshot.hasError) {
        return TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Загрузить «Продолжить просмотр» ещё раз'),
        );
      }
      final entries = snapshot.data;
      if (entries == null || entries.isEmpty) return const SizedBox.shrink();
      final navigation = ReleasesScope.navigationInteractorOf(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Продолжить просмотр',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              spacing: 8,
              children: [
                for (final entry in entries) ...[
                  ActionChip(
                    avatar: const Icon(Icons.play_arrow),
                    label: Text(
                      '${entry.releaseName} · серия ${entry.number} · ${_time(entry.position)}',
                    ),
                    onPressed: () => navigation.openEpisode(entry.episodeId),
                  ),
                  menu(entry),
                ],
              ],
            ),
          ),
          if (entries.length > 4)
            TextButton(
              onPressed: onShowUnwatched,
              child: const Text('Все недосмотренные эпизоды'),
            ),
        ],
      );
    },
  );
}

class _EntryTile extends StatelessWidget {
  final PlaybackEntry entry;
  final Widget menu;
  const _EntryTile({required this.entry, required this.menu});

  @override
  Widget build(BuildContext context) {
    final navigation = ReleasesScope.navigationInteractorOf(context);
    final remaining = (entry.duration - entry.position).inSeconds / 60;
    final status = switch ((entry.completed, entry.duration)) {
      (true, _) => 'Просмотрено',
      (_, Duration.zero) => _time(entry.position),
      _ =>
        '${_time(entry.position)} из ${_time(entry.duration)}'
            ' · осталось ${remaining < 1 ? 1 : remaining.round()} мин',
    };
    return ListTile(
      leading: Icon(entry.completed ? Icons.replay : Icons.play_circle_outline),
      title: Text(entry.releaseName),
      subtitle: Text('Серия ${entry.number} · $status'),
      onTap: () => navigation.openEpisode(entry.episodeId),
      trailing: menu,
    );
  }
}

String _time(Duration value) =>
    '${value.inMinutes}:${value.inSeconds.remainder(60).toString().padLeft(2, '0')}';

enum _Change {
  finish('Не удалось отметить серию просмотренной'),
  remove('Не удалось убрать эпизод из истории'),
  restore('Не удалось восстановить серию в истории');

  final String error;
  const _Change(this.error);
}

class _EntryMenu extends StatelessWidget {
  final PlaybackEntry entry;
  final bool busy;
  final ValueChanged<_Change> onChange;
  const _EntryMenu({
    required this.entry,
    required this.busy,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    final navigation = ReleasesScope.navigationInteractorOf(context);
    return PopupMenuButton<String>(
      enabled: !busy,
      tooltip: 'Действия с эпизодом',
      itemBuilder: (context) => [
        if (!entry.completed)
          PopupMenuItem(
            value: 'finish',
            onTap: () => onChange(_Change.finish),
            child: const Text('Я досмотрел'),
          ),
        PopupMenuItem(
          value: 'open',
          onTap: () => navigation.openRelease(entry.releaseAlias),
          child: const Text('Открыть релиз'),
        ),
        PopupMenuItem(
          value: 'remove',
          onTap: () => onChange(_Change.remove),
          child: const Text('Убрать из истории'),
        ),
      ],
    );
  }
}

class _Filters extends StatelessWidget {
  final HistoryPeriod? period;
  final bool? watched;
  final Map<String, int> counts;
  final void Function(HistoryPeriod?, bool?) onChange;
  const _Filters({
    required this.period,
    required this.watched,
    required this.counts,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 8,
        children: [
          for (final item in [null, ...HistoryPeriod.values])
            FilterChip(
              label: Text(
                _label(switch (item) {
                  null => 'Всё время',
                  HistoryPeriod.week => 'Последние 7 дней',
                  HistoryPeriod.month => 'Последние 30 дней',
                  _ => item.label,
                }, counts[item?.name]),
              ),
              selected: item == period,
              onSelected: (selected) =>
                  onChange(selected ? item : null, watched),
            ),
        ],
      ),
      Wrap(
        spacing: 8,
        children: [
          for (final item in [null, false, true])
            FilterChip(
              label: Text(switch (item) {
                null => 'Все',
                true => _label('Досмотренные', counts['watched']),
                false => _label('Недосмотренные', counts['unwatched']),
              }),
              selected: item == watched,
              onSelected: (selected) =>
                  onChange(period, selected ? item : null),
            ),
        ],
      ),
    ],
  );

  String _label(String text, int? count) =>
      count == null ? text : '$text · $count';
}

class _EmptyHistory extends StatelessWidget {
  final bool hasFilters;
  final bool hasPrevious;
  final VoidCallback onReset;
  final VoidCallback onFirst;
  const _EmptyHistory({
    required this.hasFilters,
    required this.hasPrevious,
    required this.onReset,
    required this.onFirst,
  });

  @override
  Widget build(BuildContext context) {
    final catalog = SiteLink.tryParse('/anime/catalog');
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        spacing: 8,
        children: [
          if (hasPrevious) ...[
            const Text('На этой странице нет серий'),
            FilledButton(onPressed: onFirst, child: const Text('К началу')),
          ] else if (hasFilters)
            const Text(
              'Ничего не нашлось. Выберите другой период или сбросьте фильтры.',
            )
          else ...[
            const Text('В истории пока нет серий'),
            if (catalog != null)
              FilledButton(
                onPressed: () => catalog.open(context),
                child: const Text('Открыть каталог'),
              ),
          ],
          if (hasFilters)
            TextButton(onPressed: onReset, child: const Text('Сбросить всё')),
        ],
      ),
    );
  }
}

class _DayHeading extends StatelessWidget {
  final DateTime date;
  const _DayHeading({required this.date});

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final formatted = MaterialLocalizations.of(context).formatShortDate(date);
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final label = DateUtils.isSameDay(date, today)
        ? 'Сегодня · $formatted'
        : DateUtils.isSameDay(date, yesterday)
        ? 'Вчера · $formatted'
        : formatted;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Text(label, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}
