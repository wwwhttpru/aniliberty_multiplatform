import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps edits private until the user applies them.
class LibraryFilterDialog extends StatefulWidget {
  final ILibraryRepository library;
  final LibrarySection section;
  final LibraryFilters filters;
  const LibraryFilterDialog({
    required this.library,
    required this.section,
    required this.filters,
    super.key,
  });

  @override
  State<LibraryFilterDialog> createState() => _LibraryFilterDialogState();
}

class _LibraryFilterDialogState extends State<LibraryFilterDialog> {
  late Future<FilterOptions> _options;
  late final LibraryFilters _draft;
  @override
  void initState() {
    super.initState();
    _options = widget.library.options(widget.section);
    _draft = widget.filters.map((key, values) => MapEntry(key, values.toSet()));
  }

  void _reload() => setState(() {
    _options = widget.library.options(widget.section);
  });

  void _select(LibraryFilter filter, String key, bool selected) {
    setState(() {
      final values = _draft.putIfAbsent(filter, () => <String>{});
      if (filter == LibraryFilter.sorting) values.clear();
      if (selected) {
        values.add(key);
      } else {
        values.remove(key);
      }
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Фильтры'),
    content: SizedBox(
      width: 560,
      child: SingleChildScrollView(
        child: FutureBuilder<FilterOptions>(
          future: _options,
          builder: (context, snapshot) {
            if (snapshot.hasError) return ErrorLayout(onTap: _reload);
            final options = snapshot.data;
            if (options == null) return const LinearProgressIndicator();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final filter in LibraryFilter.values)
                  if (options[filter] case final choices?
                      when choices.isNotEmpty)
                    ExpansionTile(
                      title: Text(filter.label),
                      children: [
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final entry in choices.entries)
                              FilterChip(
                                label: Text(entry.value),
                                selected:
                                    _draft[filter]?.contains(entry.key) ??
                                    false,
                                onSelected: (selected) =>
                                    _select(filter, entry.key, selected),
                              ),
                          ],
                        ),
                      ],
                    ),
              ],
            );
          },
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => setState(_draft.clear),
        child: const Text('Сбросить'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _draft),
        child: const Text('Применить'),
      ),
    ],
  );
}
