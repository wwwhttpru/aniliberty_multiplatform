import 'package:material_ui/material_ui.dart';

enum SeekButtonDirection { prev, next }

class SeekButton extends StatelessWidget {
  final VoidCallback onTap;
  final SeekButtonDirection direction;
  final bool isProgress;

  const SeekButton({
    required this.onTap,
    required this.direction,
    required this.isProgress,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: direction == SeekButtonDirection.prev
          ? 'Назад на 10 секунд'
          : 'Вперёд на 10 секунд',
      onPressed: isProgress ? null : onTap,
      icon: switch (direction) {
        SeekButtonDirection.prev => const Icon(Icons.replay_10),
        SeekButtonDirection.next => const Icon(Icons.forward_10),
      },
      color: colorScheme.onSurface,
      disabledColor: colorScheme.onSurface.withValues(alpha: 0.38),
    );
  }
}
