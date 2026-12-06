import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A compact inspector value. Tap to enter a value or drag to adjust it.
class EditorNumberField extends StatefulWidget {
  final String label, unit;
  final double value, min, max, scale;
  final int digits;
  final bool enabled;
  final ValueChanged<double> onChanged;

  const EditorNumberField({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.unit = '',
    this.scale = 1,
    this.digits = 1,
    this.enabled = true,
  });

  @override
  State<EditorNumberField> createState() => _EditorNumberFieldState();
}

class _EditorNumberFieldState extends State<EditorNumberField> {
  double _dragValue = 0;
  bool _focused = false;

  bool get _enabled => widget.enabled && widget.max > widget.min;
  double get _step => math.pow(10, -widget.digits) / widget.scale;

  String _format(double value) =>
      (value * widget.scale).toStringAsFixed(widget.digits);

  double _round(double value) => (double.parse(_format(value)) / widget.scale)
      .clamp(widget.min, widget.max);

  void _adjust(double value) {
    final rounded = _round(value);
    if (rounded != widget.value) widget.onChanged(rounded);
  }

  Future<void> _edit() async {
    final value = await showDialog<double>(
      context: context,
      builder: (context) {
        final form = GlobalKey<FormState>();
        double? entered;

        void apply() {
          if (form.currentState!.validate()) Navigator.pop(context, entered);
        }

        return AlertDialog(
          title: Text('Edit ${widget.label.toLowerCase()}'),
          content: Form(
            key: form,
            child: TextFormField(
              autofocus: true,
              initialValue: _format(widget.value),
              keyboardType: TextInputType.numberWithOptions(
                decimal: true,
                signed: widget.min < 0,
              ),
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: widget.label,
                suffixText: widget.unit.trim(),
              ),
              onFieldSubmitted: (_) => apply(),
              validator: (text) {
                final number = double.tryParse(
                  text!.trim().replaceAll(',', '.'),
                );
                if (number == null || !number.isFinite) return 'Enter a number';
                final value = number / widget.scale;
                if ((value < widget.min &&
                        number != double.parse(_format(widget.min))) ||
                    (value > widget.max &&
                        number != double.parse(_format(widget.max)))) {
                  return '${_format(widget.min)} to ${_format(widget.max)}${widget.unit}';
                }
                entered = value.clamp(widget.min, widget.max);
                return null;
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(onPressed: apply, child: const Text('Apply')),
          ],
        );
      },
    );
    if (mounted && _enabled && value != null && value != widget.value) {
      widget.onChanged(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final inputs = InputDecorationTheme.of(context);
    final border =
        switch ((_enabled, _focused)) {
          (false, _) => inputs.disabledBorder,
          (true, true) => inputs.focusedBorder,
          (true, false) => inputs.enabledBorder,
        } ??
        const OutlineInputBorder(borderRadius: BorderRadius.zero);
    final value = '${_format(widget.value)}${widget.unit}';
    final next = _round(widget.value + _step);
    final previous = _round(widget.value - _step);
    final increase = _enabled && widget.value < widget.max
        ? () => _adjust(widget.value + _step)
        : null;
    final decrease = _enabled && widget.value > widget.min
        ? () => _adjust(widget.value - _step)
        : null;
    final field = Ink(
      decoration: ShapeDecoration(
        color: inputs.fillColor ?? colors.surfaceContainerLow,
        shape: border,
      ),
      child: Container(
        constraints: const BoxConstraints(minWidth: 76),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: theme.textTheme.labelLarge?.copyWith(
            color: _enabled ? colors.primary : colors.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );

    final row = Row(
      children: [
        Expanded(
          flex: 3,
          child: ExcludeSemantics(
            child: Text(widget.label, style: theme.textTheme.bodySmall),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Semantics(
              container: true,
              label: widget.label,
              value: value,
              button: true,
              enabled: _enabled,
              onTap: _enabled ? _edit : null,
              onIncrease: increase,
              onDecrease: decrease,
              increasedValue: increase == null
                  ? null
                  : '${_format(next)}${widget.unit}',
              decreasedValue: decrease == null
                  ? null
                  : '${_format(previous)}${widget.unit}',
              excludeSemantics: true,
              child: CallbackShortcuts(
                bindings: {
                  if (increase != null)
                    const SingleActivator(LogicalKeyboardKey.arrowRight):
                        increase,
                  if (decrease != null)
                    const SingleActivator(LogicalKeyboardKey.arrowLeft):
                        decrease,
                },
                child: Tooltip(
                  message: 'Edit ${widget.label}',
                  child: GestureDetector(
                    onHorizontalDragStart: _enabled
                        ? (_) => _dragValue = widget.value
                        : null,
                    onHorizontalDragUpdate: _enabled
                        ? (details) {
                            final sensitivity = math.max(
                              _step,
                              (widget.max - widget.min) / 160,
                            );
                            _dragValue =
                                (_dragValue + details.delta.dx * sensitivity)
                                    .clamp(widget.min, widget.max);
                            _adjust(_dragValue);
                          }
                        : null,
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        mouseCursor: _enabled
                            ? SystemMouseCursors.resizeColumn
                            : null,
                        onFocusChange: (focused) =>
                            setState(() => _focused = focused),
                        onTap: _enabled ? _edit : null,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Align(
                            widthFactor: 1,
                            heightFactor: 1,
                            child: field,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: colors.outlineVariant.withValues(alpha: .5),
          ),
        ),
      ),
      child: row,
    );
  }
}
