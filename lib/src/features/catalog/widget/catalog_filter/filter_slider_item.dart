import 'package:aniliberty_multiplatform/src/features/catalog/domain/catalog_year_presets.dart';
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
  late List<_YearPreset> _presets;
  int _currentYear = DateTime.timestamp().year;

  @override
  void initState() {
    super.initState();
    _notifier = ValueNotifier(_initialValue());
    _presets = _createPresets();
  }

  @override
  void didUpdateWidget(covariant FilterSliderItem oldWidget) {
    super.didUpdateWidget(oldWidget);

    final boundsChanged =
        widget.min != oldWidget.min || widget.max != oldWidget.max;

    // The filter can stay open across a UTC year boundary.
    final currentYear = DateTime.timestamp().year;
    if (boundsChanged || currentYear != _currentYear) {
      _currentYear = currentYear;
      _presets = _createPresets();
    }

    if (boundsChanged ||
        widget.minCurrent != oldWidget.minCurrent ||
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
      builder: (context, value, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          if (_presets.isNotEmpty)
            _YearPresets(
              presets: _presets,
              selected: value,
              onSelected: _onChangeEnd,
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

  List<_YearPreset> _createPresets() {
    if (widget.min == widget.max) {
      return const [];
    }

    final periods = buildCatalogYearPresets(
      minYear: widget.min,
      maxYear: widget.max,
      currentYear: _currentYear,
    );

    return [
      for (final period in periods)
        (
          range: RangeValues(
            period.fromYear.toDouble(),
            period.toYear.toDouble(),
          ),
          label: _presetLabel(period.fromYear, period.toYear),
        ),
    ];
  }

  String _presetLabel(int start, int end) {
    if (end == 1999) {
      return 'до 2000';
    }

    return start == end ? '$start' : '$start–$end';
  }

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

typedef _YearPreset = ({RangeValues range, String label});

class _YearPresets extends StatelessWidget {
  final List<_YearPreset> presets;
  final RangeValues selected;
  final ValueChanged<RangeValues> onSelected;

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
          label: Text(preset.label),
          selected: selected == preset.range,
          showCheckmark: false,
          onSelected: (_) => onSelected(preset.range),
        ),
    ],
  );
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
