import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'path.dart';
import 'properties.dart';
import 'state_value.dart';
import 'text_box.dart';
import 'ui_element.dart';

/// A field of a number with two signs that change it.
///
/// The control follows the field of a number of GTK: the field holds the
/// number, the signs at the end of it raise the number and lower it, and the
/// arrow keys do the same. The text of the field is the truth of the number:
/// a person may type a number that is not there yet, and the control tells
/// the program about it as soon as it is a number.
class NumberField extends TextBox {
  NumberField({
    super.text,
    super.fontSize,
    super.color,
    super.background,
    super.selectionColor,
    super.caretColor,
    super.compositionColor,
    super.compositionUnderlineColor,
    super.cornerRadius,
    super.borderColor,
    super.borderWidth,
    double? value,
    double minimum = defaultMinimum,
    double maximum = defaultMaximum,
    double step = defaultStep,
    int digits = defaultDigits,
  }) {
    setValue(minimumProperty, minimum);
    setValue(maximumProperty, maximum);
    setValue(stepProperty, step);
    setValue(digitsProperty, digits);
    if (value != null) {
      this.value = value;
    } else {
      _syncValueFromText();
    }
    // The signs of the field hear the press before the text of it does, so a
    // press on a sign does not move the caret of the field.
    addHandler(UIElement.previewPointerDown, _previewPointerDown);
  }

  /// The color of the signs of the field.
  static const defaultSpinColor = Color(0xFF6B6B70);

  /// The room the signs of the field take.
  static const double spinWidth = 18;

  /// The room between the text of the field and the signs.
  static const double spinGap = 4;

  /// The least number the field holds.
  static const defaultMinimum = double.negativeInfinity;

  /// The greatest number the field holds.
  static const defaultMaximum = double.infinity;

  /// The step the field changes the number by.
  static const defaultStep = 1.0;

  /// The number of the digits after the point that the field shows.
  static const defaultDigits = 0;

  /// The number of the field.
  ///
  /// The number is the text of the field read as a number. It is null when the
  /// text is not a number yet, so a program knows that the field holds
  /// something that cannot be used.
  static const valueProperty = DuiProperty<NumberField, double?>(
    name: 'value',
    defaultValue: null,
    affectsMeasure: true,
  );

  /// The least number the field holds.
  static const minimumProperty = DuiProperty<NumberField, double>(
    name: 'minimum',
    defaultValue: defaultMinimum,
    affectsMeasure: true,
  );

  /// The greatest number the field holds.
  static const maximumProperty = DuiProperty<NumberField, double>(
    name: 'maximum',
    defaultValue: defaultMaximum,
    affectsMeasure: true,
  );

  /// The step the field changes the number by.
  static const stepProperty = DuiProperty<NumberField, double>(
    name: 'step',
    defaultValue: defaultStep,
    affectsMeasure: true,
  );

  /// The number of the digits after the point that the field shows.
  static const digitsProperty = DuiProperty<NumberField, int>(
    name: 'digits',
    defaultValue: defaultDigits,
    affectsMeasure: true,
  );

  /// The color of the signs of the field.
  ///
  /// The value holds the color of the signs in every state of the field, so a
  /// theme can tell how the signs look under the pointer and under the focus.
  static const spinColorProperty = DuiProperty<NumberField, StateValue<Color>>(
    name: 'spinColor',
    defaultValue: StateValue.constant(defaultSpinColor),
    affectsPaint: true,
  );

  final _valueHandlers = <void Function(NumberField field)>[];

  bool _isWritingText = false;

  /// The number of the field.
  double? get value => getValue(valueProperty);
  set value(double? newValue) {
    if (newValue == null) {
      if (value == null) return;
      setValue(valueProperty, null);
      _writeText('');
      return;
    }
    final limited = _limit(newValue);
    if (value == limited) return;
    setValue(valueProperty, limited);
    _writeText(formatValue(limited));
  }

  /// The least number the field holds.
  double get minimum => getValue(minimumProperty);
  set minimum(double newValue) {
    if (minimum == newValue) return;
    setValue(minimumProperty, newValue);
    _applyLimits();
  }

  /// The greatest number the field holds.
  double get maximum => getValue(maximumProperty);
  set maximum(double newValue) {
    if (maximum == newValue) return;
    setValue(maximumProperty, newValue);
    _applyLimits();
  }

  /// The step the field changes the number by.
  double get step => getValue(stepProperty);
  set step(double newValue) {
    if (step == newValue) return;
    setValue(stepProperty, newValue);
  }

  /// The number of the digits after the point that the field shows.
  int get digits => getValue(digitsProperty);
  set digits(int newValue) {
    if (digits == newValue) return;
    setValue(digitsProperty, newValue);
    final current = value;
    if (current != null) _writeText(formatValue(current));
  }

  /// The color of the signs of the field.
  StateValue<Color> get spinColor => getValue(spinColorProperty);
  set spinColor(StateValue<Color> newValue) =>
      setValue(spinColorProperty, newValue);

  /// The color of the signs that fits the state of the field right now.
  Color get resolvedSpinColor => spinColor.resolve(state) ?? defaultSpinColor;

  /// Adds a handler that runs when the number of the field changes.
  void addValueChangedHandler(void Function(NumberField field) handler) =>
      _valueHandlers.add(handler);

  /// Removes a handler that runs when the number of the field changes.
  void removeValueChangedHandler(void Function(NumberField field) handler) =>
      _valueHandlers.remove(handler);

  /// Raises the number of the field by the step.
  void increase() => _changeBy(step);

  /// Lowers the number of the field by the step.
  void decrease() => _changeBy(-step);

  /// The text of a number with the digits of the field.
  String formatValue(double number) {
    if (digits <= 0) return number.round().toString();
    var text = number.toStringAsFixed(digits);
    if (!text.contains('.')) return text;
    while (text.endsWith('0')) {
      text = text.substring(0, text.length - 1);
    }
    if (text.endsWith('.')) {
      text = text.substring(0, text.length - 1);
    }
    return text;
  }

  /// The room the signs take at the end of the field.
  double get spinRoom => spinWidth + spinGap;

  /// The area the sign that raises the number takes.
  Rect get increaseBounds => _spinBounds(isTop: true);

  /// The area the sign that lowers the number takes.
  Rect get decreaseBounds => _spinBounds(isTop: false);

  Rect _spinBounds({required bool isTop}) {
    final area = textPart.bounds;
    if (area.width <= 0) return Rect.zero;
    final height = bounds.height / 2;
    return Rect.fromLTWH(
      area.right + spinGap,
      isTop ? bounds.top : bounds.top + height,
      spinWidth,
      height,
    );
  }

  @override
  Size measureContentCore(Size availableSize) {
    final size = super.measureContentCore(availableSize);
    return Size(size.width + spinRoom, size.height);
  }

  @override
  Rect partRect(UIElement part, Rect contentRect) {
    final rect = super.partRect(part, contentRect);
    if (!identical(part, textPart)) return rect;
    return Rect.fromLTWH(
      rect.left,
      rect.top,
      rect.right - rect.left - spinRoom,
      rect.bottom - rect.top,
    );
  }

  @override
  void renderContentCore(DrawingContext context) {
    super.renderContentCore(context);
    final top = increaseBounds;
    if (top.width <= 0) return;
    final color = resolvedSpinColor;
    _drawTriangle(context, top, color, pointsUp: true);
    _drawTriangle(context, decreaseBounds, color, pointsUp: false);
  }

  /// Draws the sign of the field as a triangle.
  void _drawTriangle(
    DrawingContext context,
    Rect area,
    Color color, {
    required bool pointsUp,
  }) {
    final center = area.left + area.width / 2;
    final middle = area.top + area.height / 2;
    final half = area.width / 2 - 3;
    final path = Path();
    if (pointsUp) {
      path
        ..moveTo(Point(center, middle - half * 0.6))
        ..lineTo(Point(center - half, middle + half * 0.5))
        ..lineTo(Point(center + half, middle + half * 0.5))
        ..close();
    } else {
      path
        ..moveTo(Point(center, middle + half * 0.6))
        ..lineTo(Point(center - half, middle - half * 0.5))
        ..lineTo(Point(center + half, middle - half * 0.5))
        ..close();
    }
    context.drawPath(path, Paint(color));
  }

  @override
  void onDuiPropertyChanged<T>(
    DuiProperty<dynamic, T> property,
    T oldValue,
    T newValue,
  ) {
    super.onDuiPropertyChanged(property, oldValue, newValue);
    if (identical(property, TextBox.textProperty)) {
      _syncValueFromText();
      return;
    }
    if (identical(property, valueProperty)) {
      for (final handler in List<void Function(NumberField field)>.of(
        _valueHandlers,
      )) {
        handler(this);
      }
    }
  }

  /// Reads the number of the text of the field.
  void _syncValueFromText() {
    if (_isWritingText) return;
    final parsed = double.tryParse(text.trim());
    if (parsed == null) {
      if (value != null) setValue(valueProperty, null);
      return;
    }
    final limited = _limit(parsed);
    if (value != limited) setValue(valueProperty, limited);
  }

  /// Puts the number into the text of the field.
  void _writeText(String newText) {
    if (text == newText) return;
    _isWritingText = true;
    try {
      text = newText;
    } finally {
      _isWritingText = false;
    }
  }

  /// Keeps the number inside the limits of the field.
  double _limit(double number) {
    var limited = number;
    final min = minimum;
    final max = maximum;
    if (limited < min) limited = min;
    if (limited > max) limited = max;
    return limited;
  }

  /// Keeps the number of the field inside the limits of it.
  void _applyLimits() {
    final current = value;
    if (current == null) return;
    final limited = _limit(current);
    if (limited == current) return;
    setValue(valueProperty, limited);
    _writeText(formatValue(limited));
  }

  /// Changes the number of the field by the step.
  void _changeBy(double delta) {
    final current = value ?? 0;
    final next = _limit(current + delta);
    if (next == current) return;
    setValue(valueProperty, next);
    _writeText(formatValue(next));
    focus();
  }

  @override
  bool handleExtraKey(KeyEventArgs args) {
    if (args.key == 'up') {
      increase();
      return true;
    }
    if (args.key == 'down') {
      decrease();
      return true;
    }
    return super.handleExtraKey(args);
  }

  /// The pointer pressed the sign of the field.
  void _previewPointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    if (increaseBounds.contains(args.position)) {
      increase();
      args.handled = true;
      return;
    }
    if (decreaseBounds.contains(args.position)) {
      decrease();
      args.handled = true;
    }
  }
}
