import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'path.dart';
import 'picker_field.dart';
import 'properties.dart';
import 'text_rendering.dart';
import 'ui_element.dart';

/// The text of a date.
typedef DatePickerFormatter = String Function(DateTime date);

/// A field that shows a date and opens a calendar to choose it.
///
/// The control follows the field of a date of GTK: the field shows the chosen
/// date, the press on it opens the calendar under the field, and the calendar
/// shows the days of the month with the arrows that change the month.
class DatePicker extends PickerField {
  DatePicker({
    DateTime? date,
    DatePickerFormatter? format,
    int firstWeekday = DateTime.monday,
  }) : _format = format {
    setValue(firstWeekdayProperty, firstWeekday);
    if (date != null) this.date = date;
  }

  /// The chosen date.
  static const dateProperty = DuiProperty<DatePicker, DateTime?>(
    name: 'date',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The day of the week the calendar starts with.
  static const firstWeekdayProperty = DuiProperty<DatePicker, int>(
    name: 'firstWeekday',
    defaultValue: DateTime.monday,
    affectsMeasure: true,
  );

  /// The width of a cell of the calendar.
  static const double cellWidth = 30;

  /// The height of a cell of the calendar.
  static const double cellHeight = 26;

  /// The height of the head of the calendar.
  static const double headerHeight = 30;

  /// The height of the row of the names of the days.
  static const double weekHeight = 20;

  /// The room around the content of the calendar.
  static const double popupPadding = 8;

  /// The names of the months.
  static const List<String> monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  /// The short names of the days of the week.
  static const List<String> weekdayNames = [
    'Mo',
    'Tu',
    'We',
    'Th',
    'Fr',
    'Sa',
    'Su',
  ];

  DatePickerFormatter? _format;

  late final _CalendarPanel _calendar = _CalendarPanel(
    owner: this,
    firstWeekday: firstWeekday,
    month: _initialMonth(),
    onDaySelected: _daySelected,
    onMonthChanged: _monthChanged,
  );

  /// The month the calendar shows at first.
  DateTime _initialMonth() {
    final value = date;
    if (value != null) return DateTime(value.year, value.month);
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  final _dateHandlers = <void Function(DatePicker picker)>[];

  /// Adds a handler that runs when the date of the field changes.
  void addDateChangedHandler(void Function(DatePicker picker) handler) =>
      _dateHandlers.add(handler);

  /// Removes a handler that runs when the date of the field changes.
  void removeDateChangedHandler(void Function(DatePicker picker) handler) =>
      _dateHandlers.remove(handler);

  @override
  void raiseValueChanged() {
    super.raiseValueChanged();
    for (final handler in List<void Function(DatePicker picker)>.of(
      _dateHandlers,
    )) {
      handler(this);
    }
  }

  /// The chosen date.
  ///
  /// The date is null while the field holds no date. The program sets the
  /// date, and the calendar of the field sets it too when a day is chosen.
  DateTime? get date => getValue(dateProperty);
  set date(DateTime? value) {
    if (date == value) return;
    setValue(dateProperty, value);
    if (value != null) {
      _calendar.month = DateTime(value.year, value.month);
      _calendar.selected = value;
    }
    raiseValueChanged();
  }

  /// The day of the week the calendar starts with.
  int get firstWeekday => getValue(firstWeekdayProperty);
  set firstWeekday(int value) {
    if (firstWeekday == value) return;
    setValue(firstWeekdayProperty, value);
    _calendar.firstWeekday = value;
    invalidateMeasure();
  }

  /// The text of the date in the field.
  ///
  /// The text of the date is the year, the month and the day of it.
  DatePickerFormatter? get format => _format;
  set format(DatePickerFormatter? value) {
    if (_format == value) return;
    _format = value;
    invalidatePaint();
  }

  /// The text of the value that the field shows.
  @override
  String get valueText {
    final value = date;
    if (value == null) return '';
    final formatter = _format;
    if (formatter != null) return formatter(value);
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }

  @override
  UIElement createPickerContent() => _calendar;

  /// The day of the month was chosen.
  void _daySelected(DateTime day) {
    date = day;
    closePicker();
  }

  /// The calendar moved to another month.
  void _monthChanged(DateTime month) {
    _calendar.month = month;
  }
}

/// The calendar of a field of a date.
///
/// The panel shows the month with its days and the arrows that change the
/// month. The panel is the content of the popup of the field of a date.
final class _CalendarPanel extends Control
    with TextRendering, PickerPopupSurface {
  _CalendarPanel({
    required this.owner,
    required this.onDaySelected,
    required this.onMonthChanged,
    required this.month,
    this.firstWeekday = DateTime.monday,
  }) {
    addHandler(UIElement.pointerDown, _pointerDown);
  }

  /// The field that owns the calendar.
  ///
  /// The calendar takes the colors of the field, so a theme paints the popup
  /// of the choice with the rules of the field itself.
  @override
  final PickerField owner;

  final void Function(DateTime day) onDaySelected;
  final void Function(DateTime month) onMonthChanged;

  /// The day of the week the calendar starts with.
  int firstWeekday;

  /// The month the calendar shows.
  DateTime month;

  /// The chosen day.
  DateTime? selected;

  /// The number of the days of the week that the calendar shows.
  static const int _daysInWeek = 7;

  /// The number of the rows of the days of the month.
  static const int _weeksInMonth = 6;

  /// The room around the content of the panel.
  static const double _padding = DatePicker.popupPadding;

  /// The area of the content of the panel.
  Rect get _content => bounds.deflate(const EdgeInsets.all(_padding));

  @override
  Size measureCore(Size availableSize) => Size(
    DatePicker.cellWidth * _daysInWeek + _padding * 2,
    DatePicker.headerHeight +
        DatePicker.weekHeight +
        DatePicker.cellHeight * _weeksInMonth +
        _padding * 2,
  );

  @override
  void renderCore(DrawingContext context) {
    drawPickerPopupSurface(context, bounds, owner);
    _drawHeader(context);
    _drawWeekdays(context);
    _drawDays(context);
  }

  /// Draws the name of the month and the arrows that change it.
  void _drawHeader(DrawingContext context) {
    final headerHeight = DatePicker.headerHeight;
    final area = _content;
    final layout = textLayout(
      text: '${DatePicker.monthNames[month.month - 1]} ${month.year}',
      fontSize: 13,
      maxWidth: double.infinity,
    );
    if (layout.width > 0) {
      layout.draw(
        context,
        Point(
          area.left + (area.width - layout.width) / 2,
          area.top + (headerHeight - layout.height) / 2,
        ),
        paint: Paint(owner.popupTextColor),
      );
    }
    _drawArrow(context, area.left + 10, pointsLeft: true);
    _drawArrow(context, area.right - 10, pointsLeft: false);
  }

  /// Draws the arrow that changes the month.
  void _drawArrow(
    DrawingContext context,
    double center, {
    required bool pointsLeft,
  }) {
    final middle = _content.top + DatePicker.headerHeight / 2;
    final half = 5.0;
    final path = Path();
    if (pointsLeft) {
      path
        ..moveTo(Point(center + half * 0.6, middle - half))
        ..lineTo(Point(center - half * 0.6, middle))
        ..lineTo(Point(center + half * 0.6, middle + half))
        ..close();
    } else {
      path
        ..moveTo(Point(center - half * 0.6, middle - half))
        ..lineTo(Point(center + half * 0.6, middle))
        ..lineTo(Point(center - half * 0.6, middle + half))
        ..close();
    }
    context.drawPath(path, Paint(owner.popupTextColor));
  }

  /// Draws the names of the days of the week.
  void _drawWeekdays(DrawingContext context) {
    final content = _content;
    final top = content.top + DatePicker.headerHeight;
    for (var index = 0; index < _daysInWeek; index++) {
      final name =
          DatePicker.weekdayNames[(index + firstWeekday - 1) % _daysInWeek];
      final layout = textLayout(
        text: name,
        fontSize: 11,
        maxWidth: double.infinity,
      );
      if (layout.width <= 0) continue;
      layout.draw(
        context,
        Point(
          content.left +
              index * DatePicker.cellWidth +
              (DatePicker.cellWidth - layout.width) / 2,
          top + (DatePicker.weekHeight - layout.height) / 2,
        ),
        paint: Paint(owner.popupMutedColor),
      );
    }
  }

  /// Draws the days of the month.
  void _drawDays(DrawingContext context) {
    final content = _content;
    final top = content.top + DatePicker.headerHeight + DatePicker.weekHeight;
    final first = _firstDayOfGrid();
    for (var index = 0; index < _daysInWeek * _weeksInMonth; index++) {
      final day = first.add(Duration(days: index));
      final column = index % _daysInWeek;
      final row = index ~/ _daysInWeek;
      final area = Rect.fromLTWH(
        content.left + column * DatePicker.cellWidth,
        top + row * DatePicker.cellHeight,
        DatePicker.cellWidth,
        DatePicker.cellHeight,
      );
      final inMonth = day.month == month.month;
      final chosen = _isSameDay(day, selected);
      if (chosen) {
        context.drawRoundedRect(
          area.deflate(const EdgeInsets.all(2)),
          4,
          4,
          Paint(owner.popupChosenBackground),
        );
      }
      final layout = textLayout(
        text: '${day.day}',
        fontSize: 12,
        maxWidth: double.infinity,
      );
      if (layout.width <= 0) continue;
      layout.draw(
        context,
        Point(
          area.left + (area.width - layout.width) / 2,
          area.top + (area.height - layout.height) / 2,
        ),
        paint: Paint(
          chosen
              ? owner.popupChosenColor
              : (inMonth ? owner.popupTextColor : owner.popupMutedColor),
        ),
      );
    }
  }

  /// The first day of the grid of the days.
  DateTime _firstDayOfGrid() {
    final first = DateTime(month.year, month.month);
    final offset = (first.weekday - firstWeekday + _daysInWeek) % _daysInWeek;
    return first.subtract(Duration(days: offset));
  }

  /// Whether the two days are the same day.
  bool _isSameDay(DateTime? left, DateTime? right) {
    if (left == null || right == null) return false;
    return left.year == right.year &&
        left.month == right.month &&
        left.day == right.day;
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    if (args.button != PointerButton.primary) return;
    final top = bounds.top + DatePicker.headerHeight + DatePicker.weekHeight;
    if (args.position.y < top) {
      _headerPressed(args);
      return;
    }
    final column = ((args.position.x - bounds.left) / DatePicker.cellWidth)
        .floor();
    final row = ((args.position.y - top) / DatePicker.cellHeight).floor();
    if (column < 0 || column >= _daysInWeek) return;
    if (row < 0 || row >= _weeksInMonth) return;
    final day = _firstDayOfGrid().add(
      Duration(days: row * _daysInWeek + column),
    );
    if (day.month != month.month) {
      onMonthChanged(DateTime(day.year, day.month));
    }
    onDaySelected(DateTime(day.year, day.month, day.day));
  }

  /// The head of the calendar was pressed: the arrows change the month.
  void _headerPressed(PointerEventArgs args) {
    final left = bounds.left + 10;
    final right = bounds.right - 10;
    if ((args.position.x - left).abs() <= 12) {
      onMonthChanged(DateTime(month.year, month.month - 1));
      return;
    }
    if ((args.position.x - right).abs() <= 12) {
      onMonthChanged(DateTime(month.year, month.month + 1));
    }
  }

  @override
  void onUnmounted() {
    releaseTextLayout();
    super.onUnmounted();
  }

  @override
  void onDisposed() => releaseTextLayout();
}
