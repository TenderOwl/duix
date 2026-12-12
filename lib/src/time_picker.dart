import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'picker_field.dart';
import 'properties.dart';
import 'text_rendering.dart';
import 'ui_element.dart';

/// A field that shows a time and opens a list to choose it.
///
/// The control follows the field of a time of GTK: the field shows the chosen
/// time, the press on it opens the list under the field, and the list holds
/// the hours and the minutes of it.
class TimePicker extends PickerField {
  TimePicker({
    int hour = 0,
    int minute = 0,
    int minuteStep = defaultMinuteStep,
  }) {
    setValue(minuteStepProperty, minuteStep);
    setValue(hourProperty, hour);
    setValue(minuteProperty, minute);
  }

  /// The step of the minutes of the list.
  static const int defaultMinuteStep = 5;

  /// The width of a cell of the grid.
  static const double cellWidth = 30;

  /// The height of a cell of the grid.
  static const double cellHeight = 26;

  /// The number of the columns of the grid.
  static const int columns = 4;

  /// The room around the content of the list.
  static const double popupPadding = 8;

  /// The chosen hour.
  static const hourProperty = DuiProperty<TimePicker, int>(
    name: 'hour',
    defaultValue: 0,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The chosen minute.
  static const minuteProperty = DuiProperty<TimePicker, int>(
    name: 'minute',
    defaultValue: 0,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The step of the minutes of the list.
  ///
  /// The list holds the minutes of the step only, so a step of five holds the
  /// minutes 0, 5, 10 and so on.
  static const minuteStepProperty = DuiProperty<TimePicker, int>(
    name: 'minuteStep',
    defaultValue: defaultMinuteStep,
    affectsMeasure: true,
  );

  late final _TimePanel _panel = _TimePanel(
    owner: this,
    minuteStep: minuteStep,
    onHourSelected: _hourSelected,
    onMinuteSelected: _minuteSelected,
  );

  final _timeHandlers = <void Function(TimePicker picker)>[];

  /// Adds a handler that runs when the time of the field changes.
  void addTimeChangedHandler(void Function(TimePicker picker) handler) =>
      _timeHandlers.add(handler);

  /// Removes a handler that runs when the time of the field changes.
  void removeTimeChangedHandler(void Function(TimePicker picker) handler) =>
      _timeHandlers.remove(handler);

  @override
  void raiseValueChanged() {
    super.raiseValueChanged();
    for (final handler in List<void Function(TimePicker picker)>.of(
      _timeHandlers,
    )) {
      handler(this);
    }
  }

  /// The chosen hour.
  int get hour => getValue(hourProperty);
  set hour(int value) {
    if (hour == value) return;
    setValue(hourProperty, value);
    _panel.hour = value;
    raiseValueChanged();
  }

  /// The chosen minute.
  int get minute => getValue(minuteProperty);
  set minute(int value) {
    if (minute == value) return;
    setValue(minuteProperty, value);
    _panel.minute = value;
    raiseValueChanged();
  }

  /// The step of the minutes of the list.
  int get minuteStep => getValue(minuteStepProperty);
  set minuteStep(int value) {
    if (minuteStep == value) return;
    setValue(minuteStepProperty, value);
    _panel.minuteStep = value;
    invalidateMeasure();
  }

  /// The text of the value that the field shows.
  @override
  String get valueText {
    final hours = hour.toString().padLeft(2, '0');
    final minutes = minute.toString().padLeft(2, '0');
    return '$hours:$minutes';
  }

  @override
  UIElement createPickerContent() => _panel;

  /// The hour was chosen in the list.
  void _hourSelected(int value) {
    hour = value;
  }

  /// The minute was chosen in the list.
  void _minuteSelected(int value) {
    minute = value;
    closePicker();
  }
}

/// The list of the hours and the minutes of a field of a time.
///
/// The panel holds two grids: the hours on the left and the minutes on the
/// right. The panel is the content of the popup of the field of a time.
final class _TimePanel extends Control with TextRendering, PickerPopupSurface {
  _TimePanel({
    required this.owner,
    required this.onHourSelected,
    required this.onMinuteSelected,
    required this.minuteStep,
  }) {
    addHandler(UIElement.pointerDown, _pointerDown);
  }

  /// The field that owns the list.
  ///
  /// The list takes the colors of the field, so a theme paints the popup of
  /// the choice with the rules of the field itself.
  @override
  final PickerField owner;

  final void Function(int hour) onHourSelected;
  final void Function(int minute) onMinuteSelected;

  /// The chosen hour.
  int hour = 0;

  /// The chosen minute.
  int minute = 0;

  /// The step of the minutes of the grid.
  int minuteStep;

  /// The number of the hours of the grid.
  static const int _hours = 24;

  /// The number of the minutes of the hour.
  static const int _minutes = 60;

  /// The number of the rows of the grid of the hours.
  int get _hourRows => (_hours + TimePicker.columns - 1) ~/ TimePicker.columns;

  /// The minutes of the grid.
  List<int> get _minuteValues {
    final step = minuteStep > 0 ? minuteStep : 1;
    final result = <int>[];
    for (var value = 0; value < _minutes; value += step) {
      result.add(value);
    }
    return result;
  }

  /// The number of the rows of the grid of the minutes.
  int get _minuteRows {
    final count = _minuteValues.length;
    return (count + TimePicker.columns - 1) ~/ TimePicker.columns;
  }

  /// The room around the content of the panel.
  static const double _padding = TimePicker.popupPadding;

  /// The area of the content of the panel.
  Rect get _content => bounds.deflate(const EdgeInsets.all(_padding));

  @override
  Size measureCore(Size availableSize) {
    final rows = _hourRows > _minuteRows ? _hourRows : _minuteRows;
    return Size(
      TimePicker.cellWidth * TimePicker.columns * 2 + _padding * 2,
      TimePicker.cellHeight * rows + _padding * 2,
    );
  }

  @override
  void renderCore(DrawingContext context) {
    drawPickerPopupSurface(context, bounds, owner);
    _drawHours(context);
    _drawMinutes(context);
  }

  /// Draws the grid of the hours.
  void _drawHours(DrawingContext context) {
    for (var value = 0; value < _hours; value++) {
      final area = _cellArea(value, gridLeft: _content.left);
      _drawNumber(context, area, '$value', chosen: value == hour);
    }
  }

  /// Draws the grid of the minutes.
  void _drawMinutes(DrawingContext context) {
    final values = _minuteValues;
    final left = _content.left + TimePicker.cellWidth * TimePicker.columns;
    for (var index = 0; index < values.length; index++) {
      final area = _cellArea(index, gridLeft: left);
      _drawNumber(
        context,
        area,
        '${values[index]}',
        chosen: values[index] == minute,
      );
    }
  }

  /// The area of a cell of a grid.
  Rect _cellArea(int index, {required double gridLeft}) {
    final column = index % TimePicker.columns;
    final row = index ~/ TimePicker.columns;
    return Rect.fromLTWH(
      gridLeft + column * TimePicker.cellWidth,
      _content.top + row * TimePicker.cellHeight,
      TimePicker.cellWidth,
      TimePicker.cellHeight,
    );
  }

  /// Draws a number of a grid.
  void _drawNumber(
    DrawingContext context,
    Rect area,
    String text, {
    required bool chosen,
  }) {
    if (chosen) {
      context.drawRoundedRect(
        area.deflate(const EdgeInsets.all(2)),
        4,
        4,
        Paint(owner.popupChosenBackground),
      );
    }
    final layout = textLayout(
      text: text,
      fontSize: 12,
      maxWidth: double.infinity,
    );
    if (layout.width <= 0) return;
    layout.draw(
      context,
      Point(
        area.left + (area.width - layout.width) / 2,
        area.top + (area.height - layout.height) / 2,
      ),
      paint: Paint(chosen ? owner.popupChosenColor : owner.popupTextColor),
    );
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    if (args.button != PointerButton.primary) return;
    final content = _content;
    final hoursRight = content.left + TimePicker.cellWidth * TimePicker.columns;
    if (args.position.x < hoursRight) {
      final index = _indexAt(args.position, content.left);
      if (index < 0 || index >= _hours) return;
      onHourSelected(index);
      return;
    }
    final values = _minuteValues;
    final index = _indexAt(args.position, hoursRight);
    if (index < 0 || index >= values.length) return;
    onMinuteSelected(values[index]);
  }

  /// The number of the cell under the position.
  int _indexAt(Point position, double gridLeft) {
    final column = ((position.x - gridLeft) / TimePicker.cellWidth).floor();
    final row = ((position.y - _content.top) / TimePicker.cellHeight).floor();
    if (column < 0 || column >= TimePicker.columns) return -1;
    if (row < 0) return -1;
    return row * TimePicker.columns + column;
  }

  @override
  void onUnmounted() {
    releaseTextLayout();
    super.onUnmounted();
  }

  @override
  void onDisposed() => releaseTextLayout();
}
