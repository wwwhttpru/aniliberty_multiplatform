import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:aniliberty_multiplatform/src/features/queue/domain/episode_queue.dart';
import 'package:aniliberty_multiplatform/src/features/queue/domain/queue_playback.dart';
import 'package:aniliberty_multiplatform/src/features/queue/widget/queue_scope.dart';
import 'package:material_ui/material_ui.dart';

class QueueScreen extends StatelessWidget {
  const QueueScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = QueueScope.maybeOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Очередь просмотра')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 840),
            child: scope == null
                ? const Center(child: Text('Очередь недоступна'))
                : _QueueList(queue: scope.queue, onPlay: scope.onPlay),
          ),
        ),
      ),
    );
  }
}

class QueueDrawer extends StatelessWidget {
  final QueuePlayback playback;
  const QueueDrawer({required this.playback, super.key});

  @override
  Widget build(BuildContext context) => Drawer(
    child: SafeArea(
      child: Column(
        children: [
          ListTile(
            title: const Text('Очередь просмотра'),
            trailing: IconButton(
              tooltip: 'Закрыть',
              onPressed: Scaffold.of(context).closeDrawer,
              icon: const Icon(Icons.close),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _QueueList(
              queue: playback.queue,
              active: playback.activeId,
              onPlay: (id) {
                Scaffold.of(context).closeDrawer();
                if (id != playback.activeId) playback.select(id);
              },
            ),
          ),
        ],
      ),
    ),
  );
}

class _QueueList extends StatelessWidget {
  final EpisodeQueue queue;
  final ValueChanged<String> onPlay;
  final String? active;
  const _QueueList({required this.queue, required this.onPlay, this.active});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: queue,
    builder: (context, _) {
      if (queue.loading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (!queue.available) {
        return Center(
          child: TextButton(
            onPressed: queue.load,
            child: const Text('Не удалось открыть очередь. Повторить'),
          ),
        );
      }
      final first = queue.items.firstOrNull;
      return Column(
        children: [
          if (queue.writeFailed)
            TextButton(
              onPressed: queue.save,
              child: const Text('Не удалось сохранить очередь. Повторить'),
            ),
          if (first == null)
            const Expanded(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Очередь пуста. Добавьте серию через меню эпизода на странице релиза.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            )
          else ...[
            if (active == null)
              Padding(
                padding: const EdgeInsets.all(8),
                child: FilledButton.icon(
                  onPressed: () => onPlay(first.id),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Смотреть по порядку'),
                ),
              ),
            Expanded(
              child: ReorderableListView.builder(
                buildDefaultDragHandles: false,
                itemCount: queue.items.length,
                onReorderItem: queue.move,
                itemBuilder: (context, index) {
                  final item = queue.items.elementAtOrNull(index);
                  if (item == null) {
                    return SizedBox.shrink(key: ValueKey(index));
                  }
                  return _QueueRow(
                    key: ValueKey(item.id),
                    queue: queue,
                    item: item,
                    index: index,
                    selected: item.id == active,
                    onTap: () => onPlay(item.id),
                  );
                },
              ),
            ),
          ],
        ],
      );
    },
  );
}

enum _Action { up, down, remove }

class _QueueRow extends StatelessWidget {
  final EpisodeQueue queue;
  final QueuedEpisode item;
  final int index;
  final bool selected;
  final VoidCallback onTap;

  const _QueueRow({
    required this.queue,
    required this.item,
    required this.index,
    required this.selected,
    required this.onTap,
    super.key,
  });

  void _apply(_Action action) {
    final current = queue.items.indexWhere((value) => value.id == item.id);
    if (current < 0) return;
    switch (action) {
      case _Action.up:
        queue.move(current, current - 1);
      case _Action.down:
        queue.move(current, current + 1);
      case _Action.remove:
        queue.remove(item.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = item.preview;
    final details = [
      'Эпизод ${item.number}',
      ?item.name,
      if (item.duration > 0) '${(item.duration / 60).ceil()} мин.',
    ];
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      selected: selected,
      selectedTileColor: Theme.of(context).colorScheme.secondaryContainer,
      leading: ReorderableDragStartListener(
        index: index,
        child: Tooltip(
          message: 'Перетащите для сортировки',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 32,
                height: 48,
                child: Icon(Icons.drag_handle),
              ),
              if (image != null &&
                  image.startsWith('/') &&
                  MediaQuery.sizeOf(context).width > 600)
                SizedBox.square(
                  dimension: 44,
                  child: StorageNetworkImage(src: image),
                ),
            ],
          ),
        ),
      ),
      title: Text(
        item.releaseName,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        details.join(' · '),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: onTap,
      trailing: selected && queue.items.length == 1
          ? const Icon(Icons.play_arrow)
          : PopupMenuButton<_Action>(
              tooltip: 'Действия в очереди',
              onSelected: _apply,
              itemBuilder: (_) => [
                if (index > 0)
                  const PopupMenuItem(
                    value: _Action.up,
                    child: Text('Переместить выше'),
                  ),
                if (index + 1 < queue.items.length)
                  const PopupMenuItem(
                    value: _Action.down,
                    child: Text('Переместить ниже'),
                  ),
                if (!selected)
                  const PopupMenuItem(
                    value: _Action.remove,
                    child: Text('Убрать из очереди'),
                  ),
              ],
            ),
    );
  }
}
