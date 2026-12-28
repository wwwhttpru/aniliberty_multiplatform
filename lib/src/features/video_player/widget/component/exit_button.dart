import 'package:material_ui/material_ui.dart';

class ExitButton extends StatelessWidget {
  const ExitButton({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: 'Закрыть плеер',
      onPressed: Navigator.of(context).pop,
      icon: const Icon(Icons.close),
      color: colorScheme.onSurface,
      disabledColor: colorScheme.onSurface.withValues(alpha: 0.38),
    );
  }
}
