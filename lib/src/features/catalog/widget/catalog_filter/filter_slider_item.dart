import 'dart:math' as math;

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

class _FilterSliderItemState extends State<FilterSliderItem>
    with AutomaticKeepAliveClientMixin {
  final _from = TextEditingController();
  final _to = TextEditingController();
  late RangeValues _range;

  // Keep the text fields registered for validation when scrolled off screen.
  @override
  bool get wantKeepAlive => true;

  int get _min => math.min(widget.min, widget.max);
  int get _max => math.max(widget.min, widget.max);

  RangeValues get _selection => _ordered(
    widget.minCurrent ?? _min,
    widget.maxCurrent ?? _max,
  );

  @override
  void initState() {
    super.initState();
    _sync(_selection);
  }

  @override
  void didUpdateWidget(FilterSliderItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Keep the original editing order until focus leaves both fields.
    final boundsChanged =
        widget.min != oldWidget.min || widget.max != oldWidget.max;
    final selectionChanged =
        widget.minCurrent != oldWidget.minCurrent ||
        widget.maxCurrent != oldWidget.maxCurrent;
    if (boundsChanged || (selectionChanged && _selection != _range)) {
      _range = _selection;
      // Changing controller text notifies the ancestor Form. Wait until it
      // finishes rebuilding after a route or reference update.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sync(_range);
      });
    }
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final enabled = _min < _max;
    final year = DateTime.now().year;
    return Column(
      children: [
        Focus(
          onFocusChange: _onFocusChange,
          canRequestFocus: false,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Expanded(child: _field(_from, 'От', TextInputAction.next)),
              Expanded(child: _field(_to, 'До', TextInputAction.done)),
            ],
          ),
        ),
        RangeSlider(
          min: _min.toDouble(),
          max: _max.toDouble(),
          divisions: enabled ? _max - _min : null,
          values: _range,
          labels: RangeLabels(
            _range.start.round().toString(),
            _range.end.round().toString(),
          ),
          onChanged: enabled ? _slide : null,
          onChangeEnd: enabled ? _choose : null,
        ),
        if (enabled)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (start, end) in [
                (year, year),
                (year - 1, year - 1),
                (2020, 2024),
                (2010, 2019),
                (2000, 2009),
                (_min, 1999),
              ])
                if (start <= _max && end >= _min)
                  _preset(_ordered(start, end), before2000: end == 1999),
            ],
          ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    TextInputAction action,
  ) => TextFormField(
    controller: controller,
    enabled: _min < _max,
    keyboardType: TextInputType.number,
    textInputAction: action,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(4),
    ],
    decoration: InputDecoration(
      border: const OutlineInputBorder(),
      labelText: label,
      hintText: '$_min–$_max',
    ),
    autovalidateMode: AutovalidateMode.onUserInteraction,
    validator: _validate,
    onChanged: _edit,
  );

  Widget _preset(RangeValues range, {required bool before2000}) {
    final start = range.start.round();
    final end = range.end.round();
    final label = before2000
        ? 'До 2000'
        : start == end
        ? '$start'
        : '$start–$end';
    return ChoiceChip(
      label: Text(label),
      selected: range == _range,
      onSelected: (_) => _choose(range),
    );
  }

  RangeValues _ordered(int from, int to) => RangeValues(
    math.min(from, to).clamp(_min, _max).toDouble(),
    math.max(from, to).clamp(_min, _max).toDouble(),
  );

  String? _validate(String? text) {
    if (text == null || text.isEmpty) return null;
    final year = int.tryParse(text);
    return year == null || year < _min || year > _max ? '$_min–$_max' : null;
  }

  bool get _valid =>
      _validate(_from.text) == null && _validate(_to.text) == null;

  void _edit(String _) {
    if (!_valid) return;
    final next = _ordered(
      int.tryParse(_from.text) ?? _min,
      int.tryParse(_to.text) ?? _max,
    );
    setState(() => _range = next);
    widget.onChange(next.start.round(), next.end.round());
  }

  void _onFocusChange(bool focused) {
    if (!focused && _valid) _sync(_range);
  }

  void _sync(RangeValues range) {
    _range = range;
    _from.text = range.start.round().toString();
    _to.text = range.end.round().toString();
  }

  void _slide(RangeValues range) => setState(() => _sync(range));

  void _choose(RangeValues range) {
    _slide(range);
    widget.onChange(range.start.round(), range.end.round());
  }
}
