import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/library/domain/library.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/library_actions.dart';
import 'package:aniliberty_multiplatform/src/features/library/widget/library_progress.dart';
import 'package:aniliberty_multiplatform/src/features/release/release.dart';
import 'package:material_ui/material_ui.dart';

/// Renders one bounded page with shared actions across both presentation modes.
class LibraryEntries extends StatelessWidget {
  final List<LibraryItem> items;
  final bool posters;
  final Set<int> pending;
  final LibrarySection section;
  final CollectionStatus status;
  final void Function(LibraryItem, CollectionStatus?) onChange;

  const LibraryEntries({
    required this.items,
    required this.posters,
    required this.pending,
    required this.section,
    required this.status,
    required this.onChange,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    if (posters) return _PosterGrid(items: items, menu: _menu);
    return Column(
      children: [
        for (final item in items)
          _LibraryRow(
            key: ValueKey(item.id),
            item: item,
            section: section,
            menu: _menu(item),
          ),
      ],
    );
  }

  Widget _menu(LibraryItem item) => _LibraryMenu(
    pending: pending.contains(item.id),
    current: section == LibrarySection.collections ? status : null,
    onChange: (destination) => onChange(item, destination),
  );
}

void _openRelease(BuildContext context, LibraryItem item) =>
    ReleasesScope.navigationInteractorOf(
      context,
      listen: false,
    ).openRelease('${item.id}');

class _LibraryRow extends StatelessWidget {
  final LibraryItem item;
  final LibrarySection section;
  final Widget menu;

  const _LibraryRow({
    required this.item,
    required this.section,
    required this.menu,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final available = item.alias != null;
    final details = [
      if (item.year case final year?) '$year',
      ?item.format,
      ?item.ageRating,
      if (item.isOngoing) 'Онгоинг',
    ].join(' · ');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: available ? () => _openRelease(context, item) : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _LibraryPoster(url: item.poster),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (details.isNotEmpty) Text(details),
                        if (item.genres.isNotEmpty)
                          Text(
                            item.genres.join(', '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  menu,
                ],
              ),
              if (available && section != LibrarySection.notifications) ...[
                LibraryProgress(
                  item: item,
                  allowChanges: section == LibrarySection.collections,
                ),
                LibraryActions(releaseId: item.id, compact: true),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PosterGrid extends StatelessWidget {
  final List<LibraryItem> items;
  final Widget Function(LibraryItem) menu;
  const _PosterGrid({required this.items, required this.menu});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = 8.0;
      final count = (constraints.maxWidth / 150).floor().clamp(2, 5);
      final width = (constraints.maxWidth - gap * (count - 1)) / count;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final item in items)
            SizedBox(
              width: width,
              child: Column(
                children: [
                  Semantics(
                    label: item.title,
                    button: true,
                    child: Tooltip(
                      message: item.title,
                      child: InkWell(
                        onTap: item.alias == null
                            ? null
                            : () => _openRelease(context, item),
                        child: AspectRatio(
                          aspectRatio: 2 / 3,
                          child: _LibraryPoster(url: item.poster),
                        ),
                      ),
                    ),
                  ),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      if (item.alias != null)
                        LibraryActions(releaseId: item.id, compact: true),
                      menu(item),
                    ],
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class _LibraryMenu extends StatelessWidget {
  final bool pending;
  final CollectionStatus? current;
  final ValueChanged<CollectionStatus?> onChange;

  const _LibraryMenu({
    required this.pending,
    required this.current,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    if (pending) {
      return const SizedBox.square(
        dimension: 24,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    // A null menu result dismisses the menu. A null destination removes the item.
    return PopupMenuButton<({CollectionStatus? destination})>(
      tooltip: 'Действия с релизом',
      onSelected: (choice) => onChange(choice.destination),
      itemBuilder: (context) => [
        if (current != null)
          for (final status in CollectionStatus.values)
            if (status != current)
              PopupMenuItem(
                value: (destination: status),
                child: Text('В «${status.label}»'),
              ),
        const PopupMenuItem(
          value: (destination: null),
          child: Text('Убрать из списка'),
        ),
      ],
    );
  }
}

class _LibraryPoster extends StatelessWidget {
  final String? url;
  const _LibraryPoster({required this.url});

  @override
  Widget build(BuildContext context) {
    final link = url;
    if (link == null) return const Icon(Icons.movie_outlined);
    return SizedBox(
      width: 40,
      height: 56,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: link.startsWith('https://')
            ? Image.network(
                link,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Icon(Icons.movie_outlined),
              )
            : StorageNetworkImage(src: link),
      ),
    );
  }
}
