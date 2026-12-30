import 'package:aniliberty_multiplatform/src/datasource_v2/datasource_v2.dart';
import 'package:material_ui/material_ui.dart';

class FilterSliderItem extends StatefulWidget {
  final int min;
  final int max;
  final List<ReferencesYearsValue> presets;
  final int? minCurrent;
  final int? maxCurrent;
  final void Function(int from, int to) onChange;

  const FilterSliderItem({
    required this.max,
    required this.min,
    required this.presets,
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

    final boundsChanged =
        widget.min != oldWidget.min || widget.max != oldWidget.max;
    final selectionChanged =
        widget.minCurrent != oldWidget.minCurrent ||
        widget.maxCurrent != oldWidget.maxCurrent;

    if (boundsChanged || selectionChanged) {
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
      builder: (context, value, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          if (widget.presets.isNotEmpty)
            _YearPresets(
              presets: widget.presets,
              selected: value,
              onSelected: _onPresetSelected,
            ),
          Row(
            children: [
              _TextYear(value: value.start),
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
              _TextYear(value: value.end),
            ],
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

  void _onPresetSelected(ReferencesYearsValue preset) {
    _onChangeEnd(
      RangeValues(
        preset.fromYear.toDouble(),
        preset.toYear.toDouble(),
      ),
    );
  }

  void _onChange(RangeValues value) => _notifier.value = value;

  void _onChangeEnd(RangeValues value) {
    _notifier.value = value;
    final start = value.start.toInt();
    final end = value.end.toInt();
    return widget.onChange(start, end);
  }
}

class _YearPresets extends StatelessWidget {
  final List<ReferencesYearsValue> presets;
  final RangeValues selected;
  final ValueChanged<ReferencesYearsValue> onSelected;

  const _YearPresets({
    required this.presets,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final preset in presets)
        ChoiceChip(
          label: Text(_label(preset)),
          selected: _isSelected(preset),
          showCheckmark: false,
          onSelected: (_) => onSelected(preset),
        ),
    ],
  );

  bool _isSelected(ReferencesYearsValue preset) =>
      selected.start == preset.fromYear && selected.end == preset.toYear;

  String _label(ReferencesYearsValue preset) {
    final beforeYear = preset.beforeYear;
    if (beforeYear != null) {
      return 'до $beforeYear';
    }

    final start = preset.fromYear;
    final end = preset.toYear;
    return start == end ? '$start' : '$start–$end';
  }
}

class _TextYear extends StatelessWidget {
  final double value;

  const _TextYear({required this.value});

  @override
  Widget build(BuildContext context) => Text(
    value.toInt().toString(),
    textAlign: TextAlign.start,
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: Colors.grey,
      fontFeatures: <FontFeature>[const FontFeature.tabularFigures()],
    ),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
  );
}
