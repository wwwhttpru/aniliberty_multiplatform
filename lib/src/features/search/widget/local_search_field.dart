import 'package:aniliberty_multiplatform/src/core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Filters an already loaded list, clearing the query in a single action.
class LocalSearchField extends StatefulWidget {
  final String hint;
  final ValueChanged<String> onChanged;

  const LocalSearchField({
    required this.hint,
    required this.onChanged,
    super.key,
  });

  @override
  State<LocalSearchField> createState() => _LocalSearchFieldState();
}

class _LocalSearchFieldState extends State<LocalSearchField> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    onChanged: widget.onChanged,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      hintText: widget.hint,
      prefixIcon: const Icon(Icons.search),
      border: context.resolver.inputBorder,
      suffixIcon: ValueListenableBuilder(
        valueListenable: _controller,
        builder: (context, value, _) {
          if (value.text.isEmpty) return const SizedBox.shrink();
          return IconButton(
            tooltip: 'Очистить поиск',
            onPressed: _clear,
            icon: const Icon(Icons.clear),
          );
        },
      ),
    ),
  );

  void _clear() {
    _controller.clear();
    widget.onChanged('');
  }
}
