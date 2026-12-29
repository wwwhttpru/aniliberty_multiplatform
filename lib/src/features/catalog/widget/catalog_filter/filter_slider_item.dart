import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class FilterSliderItem extends StatefulWidget {
  final int min;
  final int max;
  final int? minCurrent;
  final int? maxCurrent;
  final void Function(int from, int to) onChange;

  const FilterSliderItem({
    required this.max,
    required this.min,
    required this.minCurrent,
    required this.maxCurrent,
    required this.onChange,
    super.key,
  });

  @override
  State<FilterSliderItem> createState() => _FilterSliderItemState();
}

class _FilterSliderItemState extends State<FilterSliderItem> {
  late final ValueNotifier<RangeValues> _notifier;

  @override
  void initState() {
    super.initState();
    _notifier = ValueNotifier(_initialValue());
  }

  @override
  void didUpdateWidget(covariant FilterSliderItem oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.minCurrent != oldWidget.minCurrent ||
        widget.maxCurrent != oldWidget.maxCurrent) {
      _notifier.value = _initialValue();
    }
  }

  @override
  void dispose() {
    _notifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SliderTheme(
    data: SliderTheme.of(
      context,
    ).copyWith(showValueIndicator: ShowValueIndicator.never),
    child: ValueListenableBuilder(
      valueListenable: _notifier,
      builder: (context, value, _) => Row(
        children: [
          _YearButton(
            label: 'Год от',
            year: value.start.toInt(),
            min: widget.min,
            max: value.end.toInt(),
            onChanged: (year) =>
                _onChangeEnd(RangeValues(year.toDouble(), value.end)),
          ),
          Expanded(
            child: RangeSlider(
              onChanged: _onChange,
              onChangeEnd: _onChangeEnd,
              divisions: widget.max == widget.min
                  ? null
                  : widget.max - widget.min,
              min: widget.min.toDouble(),
              max: widget.max.toDouble(),
              labels: RangeLabels(
                value.start.toInt().toString(),
                value.end.toInt().toString(),
              ),
              values: value,
            ),
          ),
          _YearButton(
            label: 'Год до',
            year: value.end.toInt(),
            min: value.start.toInt(),
            max: widget.max,
            onChanged: (year) =>
                _onChangeEnd(RangeValues(value.start, year.toDouble())),
          ),
        ],
      ),
    ),
  );

  RangeValues _initialValue() {
    final minRange = widget.minCurrent ?? widget.min;
    final maxRange = widget.maxCurrent ?? widget.max;

    return RangeValues(minRange.toDouble(), maxRange.toDouble());
  }

  void _onChange(RangeValues value) => _notifier.value = value;

  void _onChangeEnd(RangeValues value) {
    _notifier.value = value;
    final start = value.start.toInt();
    final end = value.end.toInt();
    return widget.onChange(start, end);
  }
}

class _YearButton extends StatelessWidget {
  final String label;
  final int year;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  const _YearButton({
    required this.label,
    required this.year,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: min == max ? null : () => _editYear(context),
    child: Text('$year'),
  );

  Future<void> _editYear(BuildContext context) async {
    final fieldKey = GlobalKey<FormFieldState<String>>();

    void submit(BuildContext dialogContext) {
      final field = fieldKey.currentState;
      if (field == null || !field.validate()) {
        return;
      }

      Navigator.of(dialogContext).pop(int.tryParse(field.value ?? ''));
    }

    final result = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(label),
        content: TextFormField(
          key: fieldKey,
          initialValue: '$year',
          autofocus: true,
          selectAllOnFocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(helperText: '$min–$max'),
          validator: _validateYear,
          onFieldSubmitted: (_) => submit(context),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => submit(context),
            child: const Text('Применить'),
          ),
        ],
      ),
    );

    if (!context.mounted || result == null || result == year) {
      return;
    }

    onChanged(result);
  }

  String? _validateYear(String? value) {
    final year = int.tryParse(value ?? '');
    if (year == null || year < min || year > max) {
      return 'Укажите год от $min до $max';
    }

    return null;
  }
}
