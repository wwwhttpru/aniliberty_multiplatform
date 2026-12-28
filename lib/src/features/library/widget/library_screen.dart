import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/app/router/site_link.dart';
import 'package:aniliberty_multiplatform/src/features/auth/auth.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library_link.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/library_actions.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/library_entries.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/library_filters.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/library_progress.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/notification_preferences.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:material_ui/material_ui.dart';

/// Personal lists are hidden as soon as the session ends.
class LibraryScreen extends StatelessWidget {
  final LibrarySection section;
  final Map<String, String> arguments;
  final ValueChanged<Map<String, String>>? onArgumentsChanged;
  const LibraryScreen({
    required this.section,
    this.arguments = const {},
    this.onArgumentsChanged,
    super.key,
  });

  @override
  Widget build(BuildContext context) => AuthStateBuilder(
    builder: (context, state, _) {
      if (state.isAuthenticated) {
        return _LibraryView(
          section: section,
          link: LibraryLink.parse(section, arguments),
          onArgumentsChanged: onArgumentsChanged,
        );
      }
      return Scaffold(
        appBar: AppBar(title: Text(section.label)),
        body: Center(
          child: FilledButton(
            onPressed: () => _login(context),
            child: const Text('Войти в аккаунт'),
          ),
        ),
      );
    },
  );

  void _login(BuildContext context) => AuthScope.containerOf(
    context,
    listen: false,
  ).navigationInteractor.openLogin();
}

class _LibraryView extends StatefulWidget {
  final LibrarySection section;
  final LibraryLink link;
  final ValueChanged<Map<String, String>>? onArgumentsChanged;
  const _LibraryView({
    required this.section,
    required this.link,
    required this.onArgumentsChanged,
  });

  @override
  State<_LibraryView> createState() => _LibraryViewState();
}

class _LibraryViewState extends State<_LibraryView> {
  late final ILibraryRepository _library;
  late Future<LibraryPage> _result;
  late CollectionStatus _status;
  late int _page;
  late String _search;
  late LibraryFilters _filters;
  late final TextEditingController _query;
  bool _posters = false;
  int _refreshId = 0;
  bool _covered = false;
  final _pending = <int>{};

  @override
  void initState() {
    super.initState();
    _library = AuthScope.containerOf(context, listen: false).createLibrary();
    _query = TextEditingController();
    _restore();
  }

  Map<String, String> get _arguments => {
    if (_page > 1) 'page': '$_page',
    if (_search.isNotEmpty) 'search': _search,
    if (widget.section == LibrarySection.collections &&
        _status != CollectionStatus.planned)
      'collection': _status.name,
    if (widget.section == LibrarySection.favorites)
      for (final entry in _filters.entries)
        if (entry.value.isNotEmpty) entry.key.name: entry.value.join(','),
  };

  @override
  void didUpdateWidget(_LibraryView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!mapEquals(oldWidget.link.arguments, widget.link.arguments) &&
        !mapEquals(_arguments, widget.link.arguments)) {
      _restore();
    }
  }

  void _restore() {
    _page = widget.link.page;
    _status = widget.link.status;
    _search = widget.link.search;
    _query.text = _search;
    _filters = widget.link.filters;
    _result = _load();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _resetFilters() {
    _query.clear();
    _filters = const {};
    _submit('');
  }

  void _togglePosters() => setState(() => _posters = !_posters);

  void _openCatalog() => SiteLink.tryParse('/anime/catalog')?.open(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Popup menus and filter dialogs do not change list membership.
    final covered = !TickerMode.valuesOf(context).enabled;
    if (_covered && !covered) _result = _load();
    _covered = covered;
  }

  Future<LibraryPage> _load() => _library.load(
    widget.section,
    page: _page,
    status: widget.section == LibrarySection.collections ? _status : null,
    search: _search,
    filters: _filters,
  );

  void _refreshAll() {
    _refreshId++;
    _reload();
  }

  void _reload() => setState(() {
    _result = _load();
  });

  void _go(int page) {
    _page = page;
    _reload();
    widget.onArgumentsChanged?.call(_arguments);
  }

  void _select(CollectionStatus status) {
    _status = status;
    _go(1);
  }

  void _submit(String query) {
    _search = query.trim();
    _go(1);
  }

  Future<void> _filter() async {
    final next = await showDialog<LibraryFilters>(
      context: context,
      builder: (context) => LibraryFilterDialog(
        library: _library,
        section: widget.section,
        filters: _filters,
      ),
    );
    if (!mounted || next == null) return;
    _filters = next;
    _go(1);
  }

  Future<void> _change(
    LibraryItem item,
    int count, {
    CollectionStatus? destination,
  }) async {
    if (_pending.contains(item.id)) return;
    final original = _result;
    setState(() => _pending.add(item.id));
    try {
      switch (widget.section) {
        case LibrarySection.collections:
          await _library.setCollection(item.id, destination);
        case LibrarySection.favorites:
          await _library.setFavorite(item.id, enabled: false);
        case LibrarySection.notifications:
          await _library.setSubscription(item.id, enabled: false);
      }
      if (!mounted) return;
      if (_result == original && _page > 1 && count == 1) {
        _go(_page - 1);
      } else {
        _reload();
      }
    } on Exception catch (error) {
      if (mounted) showLibraryError(context, error);
    } finally {
      if (mounted) setState(() => _pending.remove(item.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final results = _Results(
      result: _result,
      pageIndex: _page,
      section: widget.section,
      posters: _posters,
      pending: _pending,
      status: _status,
      filtered:
          _search.isNotEmpty ||
          _filters.values.any((values) => values.isNotEmpty),
      onChange: _change,
      onPage: _go,
      onRetry: _reload,
      onReset: _resetFilters,
      onCatalog: _openCatalog,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.section.label),
        actions: [
          if (widget.section == LibrarySection.favorites)
            IconButton(
              tooltip: _posters ? 'Показать описание' : 'Только постеры',
              onPressed: _togglePosters,
              icon: Icon(_posters ? Icons.view_list_outlined : Icons.grid_view),
            ),
          IconButton(
            tooltip: 'Обновить',
            onPressed: _refreshAll,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListView(
              padding: context.spacingAll,
              children: [
                if (widget.section == LibrarySection.notifications)
                  NotificationPreferences(library: _library)
                else ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _query,
                          textInputAction: TextInputAction.search,
                          onFieldSubmitted: _submit,
                          decoration: InputDecoration(
                            hintText: 'Название релиза',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: ValueListenableBuilder(
                              valueListenable: _query,
                              builder: (_, value, _) => value.text.isEmpty
                                  ? const SizedBox.shrink()
                                  : IconButton(
                                      tooltip: 'Очистить поиск',
                                      onPressed: _clearQuery,
                                      icon: const Icon(Icons.clear),
                                    ),
                            ),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Фильтры',
                        onPressed: _filter,
                        icon: Badge(
                          isLabelVisible: _filters.values.any(
                            (values) => values.isNotEmpty,
                          ),
                          child: const Icon(Icons.tune),
                        ),
                      ),
                    ],
                  ),
                  if (widget.section == LibrarySection.collections)
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final item in CollectionStatus.values)
                          ChoiceChip(
                            label: Text(item.label),
                            selected: item == _status,
                            onSelected: (_) => _select(item),
                          ),
                      ],
                    ),
                ],
                const SizedBox(height: 12),
                if (widget.section == LibrarySection.notifications)
                  results
                else
                  LibraryActionsScope.forList(
                    key: ValueKey(_refreshId),
                    library: _library,
                    section: widget.section,
                    child: LibraryProgressScope(child: results),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _clearQuery() {
    _query.clear();
    _submit('');
  }
}

class _Results extends StatelessWidget {
  final Future<LibraryPage> result;
  final int pageIndex;
  final LibrarySection section;
  final bool posters;
  final Set<int> pending;
  final CollectionStatus status;
  final bool filtered;
  final void Function(LibraryItem, int, {CollectionStatus? destination})
  onChange;
  final ValueChanged<int> onPage;
  final VoidCallback onRetry;
  final VoidCallback onReset;
  final VoidCallback onCatalog;

  const _Results({
    required this.result,
    required this.pageIndex,
    required this.section,
    required this.posters,
    required this.pending,
    required this.status,
    required this.filtered,
    required this.onChange,
    required this.onPage,
    required this.onRetry,
    required this.onReset,
    required this.onCatalog,
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<LibraryPage>(
    future: result,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator();
      }
      final page = snapshot.data;
      if (page == null) return ErrorLayout(onTap: onRetry);
      return Column(
        children: [
          if (page.items.isEmpty)
            _EmptyList(
              filtered: filtered,
              showActions: section != LibrarySection.notifications,
              onReset: onReset,
              onCatalog: onCatalog,
            )
          else
            LibraryEntries(
              items: page.items,
              posters: posters,
              pending: pending,
              section: section,
              status: status,
              onChange: (item, destination) => onChange(
                item,
                page.items.length,
                destination: destination,
              ),
            ),
          if (page.pages > 1 || pageIndex > 1)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: pageIndex > 1 ? () => onPage(pageIndex - 1) : null,
                  icon: const Icon(Icons.chevron_left),
                  tooltip: 'Предыдущая страница',
                ),
                Flexible(
                  child: Text(
                    '$pageIndex / ${page.pages} · всего ${page.total}',
                    textAlign: TextAlign.center,
                  ),
                ),
                IconButton(
                  onPressed: pageIndex < page.pages
                      ? () => onPage(pageIndex + 1)
                      : null,
                  icon: const Icon(Icons.chevron_right),
                  tooltip: 'Следующая страница',
                ),
              ],
            ),
        ],
      );
    },
  );
}

class _EmptyList extends StatelessWidget {
  final bool filtered;
  final bool showActions;
  final VoidCallback onReset;
  final VoidCallback onCatalog;

  const _EmptyList({
    required this.filtered,
    required this.showActions,
    required this.onReset,
    required this.onCatalog,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        spacing: 12,
        children: [
          Text(filtered ? 'Ничего не нашлось' : 'В списке нет релизов'),
          if (showActions)
            OutlinedButton(
              onPressed: filtered ? onReset : onCatalog,
              child: Text(filtered ? 'Сбросить всё' : 'Открыть каталог'),
            ),
        ],
      ),
    );
  }
}
