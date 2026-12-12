import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'path.dart';
import 'picker_field.dart';
import 'properties.dart';
import 'text_layout.dart';
import 'text_rendering.dart';
import 'ui_element.dart';

/// The text of a date.
typedef DatePickerFormatter = String Function(DateTime date);

/// A field that shows a date and opens a calendar to choose it.
///
/// The control follows the field of a date of GTK: the field shows the chosen
/// date, the press on it opens the calendar under the field, and the calendar
/// shows the days of the month with the arrows that change the month. The name
/// of the month opens the months of the year, and the year opens the years of
/// a decade, so the date may be chosen in any month of any year. The keyboard
/// walks through the days of the calendar.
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

  /// The short names of the months.
  ///
  /// The grid of the months of the year is narrow, so the months stand in it
  /// with their short names.
  static const List<String> monthShortNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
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
      _calendar.focused = value;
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

  @override
  void openPicker() {
    super.openPicker();
    // The calendar takes the focus for itself, so the keyboard walks through
    // the days of it.
    _calendar.focus();
  }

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

/// The view of the calendar of a field of a date.
enum _CalendarView {
  /// The days of the month.
  days,

  /// The months of the year.
  months,

  /// The years of a decade.
  years,
}

/// A part of the name in the head of the calendar.
final class _TitlePart {
  const _TitlePart({
    required this.text,
    required this.layout,
    required this.area,
    this.view,
  });

  /// The text of the part.
  final String text;

  /// The layout of the text.
  final TextLayout layout;

  /// The place of the part in the head of the calendar.
  final Rect area;

  /// The view that the part opens.
  ///
  /// The part opens nothing when it is null.
  final _CalendarView? view;
}

/// The calendar of a field of a date.
///
/// The panel shows the month with its days and the arrows that change the
/// month. The name of the month opens the months of the year, and the year
/// opens the years of a decade, so the date may be chosen in any month of any
/// year. The panel is the content of the popup of the field of a date.
final class _CalendarPanel extends Control
    with TextRendering, PickerPopupSurface {
  _CalendarPanel({
    required this.owner,
    required this.onDaySelected,
    required this.onMonthChanged,
    required DateTime month,
    this.firstWeekday = DateTime.monday,
  }) : _month = DateTime(month.year, month.month),
       focused = DateTime(month.year, month.month, 1) {
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.keyDown, _keyDown);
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

  DateTime _month;

  /// The month the calendar shows.
  DateTime get month => _month;

  /// The calendar shows another month.
  ///
  /// The day of the month stays the same, as far as the new month has it, so
  /// the keyboard keeps its place.
  set month(DateTime value) {
    final next = DateTime(value.year, value.month);
    if (_month == next) return;
    _month = next;
    focused = _dayInMonth(next, focused.day);
    invalidatePaint();
  }

  /// The chosen day.
  DateTime? selected;

  /// The day the keyboard stands on.
  DateTime focused;

  /// The view the calendar shows.
  _CalendarView _view = _CalendarView.days;

  /// The number of the days of the week that the calendar shows.
  static const int _daysInWeek = 7;

  /// The number of the rows of the days of the month.
  static const int _weeksInMonth = 6;

  /// The number of the columns of the grid of the months.
  static const int _monthColumns = 4;

  /// The number of the rows of the grid of the months.
  static const int _monthRows = 3;

  /// The number of the columns of the grid of the years.
  static const int _yearColumns = 3;

  /// The number of the rows of the grid of the years.
  static const int _yearRows = 4;

  /// The number of the years of a decade.
  static const int _yearsOfDecade = 10;

  /// The room around the content of the panel.
  static const double _padding = DatePicker.popupPadding;

  /// The area of the content of the panel.
  Rect get _content => bounds.deflate(const EdgeInsets.all(_padding));

  /// The first year of the decade that the calendar shows.
  int get _decade => _month.year - _month.year % 10;

  @override
  Size measureCore(Size availableSize) => Size(
    DatePicker.cellWidth * _daysInWeek + _padding * 2,
    DatePicker.headerHeight + _gridHeight + _padding * 2,
  );

  /// The height of the grid under the head of the calendar.
  ///
  /// The days take the row of the names of the days with them, and the months
  /// and the years take only their own rows, so the panel of the calendar is
  /// as high as the view it shows.
  double get _gridHeight => switch (_view) {
    _CalendarView.days =>
      DatePicker.weekHeight + DatePicker.cellHeight * _weeksInMonth,
    _CalendarView.months => DatePicker.cellHeight * _monthRows,
    _CalendarView.years => DatePicker.cellHeight * _yearRows,
  };

  @override
  void renderCore(DrawingContext context) {
    drawPickerPopupSurface(context, bounds, owner);
    _drawHeader(context);
    switch (_view) {
      case _CalendarView.days:
        _drawWeekdays(context);
        _drawDays(context);
      case _CalendarView.months:
        _drawMonths(context);
      case _CalendarView.years:
        _drawYears(context);
    }
  }

  /// Draws the name of the month with the year and the arrows that change it.
  void _drawHeader(DrawingContext context) {
    final content = _content;
    for (final part in _titleParts()) {
      if (part.layout.width <= 0) continue;
      part.layout.draw(
        context,
        Point(
          part.area.left,
          content.top + (DatePicker.headerHeight - part.layout.height) / 2,
        ),
        paint: Paint(owner.popupTextColor),
      );
    }
    _drawArrow(context, content.left + 10, pointsLeft: true);
    _drawArrow(context, content.right - 10, pointsLeft: false);
  }

  /// The parts of the name in the head of the calendar.
  ///
  /// The head shows the name of the month with the year, and the parts of the
  /// name stand apart: the name of the month opens the months of the year,
  /// and the year opens the years of a decade.
  List<_TitlePart> _titleParts() {
    final texts = <String>[];
    final views = <_CalendarView?>[];
    switch (_view) {
      case _CalendarView.days:
        texts.add(DatePicker.monthNames[_month.month - 1]);
        views.add(_CalendarView.months);
        texts.add('${_month.year}');
        views.add(_CalendarView.years);
      case _CalendarView.months:
        texts.add('${_month.year}');
        views.add(_CalendarView.years);
      case _CalendarView.years:
        texts.add('${_decade}s');
        views.add(null);
    }
    // The parts of the name have their own layouts, so the texts of the
    // calendar do not throw the layouts of each other away.
    final layouts = <TextLayout>[
      for (var index = 0; index < texts.length; index++)
        namedTextLayout(
          name: 'part$index',
          text: texts[index],
          fontSize: 13,
          maxWidth: double.infinity,
        ),
    ];
    final gap = texts.length > 1 ? 6.0 : 0.0;
    final total =
        layouts.fold<double>(0, (sum, layout) => sum + layout.width) +
        gap * (layouts.length - 1);
    final content = _content;
    var left = content.left + (content.width - total) / 2;
    final parts = <_TitlePart>[];
    for (var index = 0; index < texts.length; index++) {
      final layout = layouts[index];
      parts.add(
        _TitlePart(
          text: texts[index],
          layout: layout,
          area: Rect.fromLTWH(
            left,
            content.top,
            layout.width,
            DatePicker.headerHeight,
          ),
          view: views[index],
        ),
      );
      left += layout.width + gap;
    }
    return parts;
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
      final inMonth = day.month == _month.month;
      final chosen = _isSameDay(day, selected);
      final focused = _isSameDay(day, this.focused);
      if (chosen) {
        context.drawRoundedRect(
          area.deflate(const EdgeInsets.all(2)),
          4,
          4,
          Paint(owner.popupChosenBackground),
        );
      } else if (focused) {
        // The day under the keyboard stands out, so the keyboard shows where
        // it is.
        context.drawRoundedRect(
          area.deflate(const EdgeInsets.all(2)),
          4,
          4,
          Paint(owner.popupMutedColor, opacity: 0.25),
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

  /// Draws the months of the year.
  void _drawMonths(DrawingContext context) {
    final area = _gridArea(_monthColumns, _monthRows);
    for (var index = 0; index < 12; index++) {
      final column = index % _monthColumns;
      final row = index ~/ _monthColumns;
      final cell = Rect.fromLTWH(
        area.left + column * DatePicker.cellWidth,
        area.top + row * DatePicker.cellHeight,
        DatePicker.cellWidth,
        DatePicker.cellHeight,
      );
      final chosen =
          selected != null &&
          selected!.year == _month.year &&
          selected!.month == index + 1;
      final underKeyboard =
          focused.year == _month.year && focused.month == index + 1;
      if (chosen) {
        context.drawRoundedRect(
          cell.deflate(const EdgeInsets.all(2)),
          4,
          4,
          Paint(owner.popupChosenBackground),
        );
      } else if (underKeyboard) {
        // The month under the keyboard stands out, so the keyboard shows where
        // it is.
        context.drawRoundedRect(
          cell.deflate(const EdgeInsets.all(2)),
          4,
          4,
          Paint(owner.popupMutedColor, opacity: 0.25),
        );
      }
      final layout = textLayout(
        text: DatePicker.monthShortNames[index],
        fontSize: 11,
        maxWidth: double.infinity,
      );
      if (layout.width <= 0) continue;
      layout.draw(
        context,
        Point(
          cell.left + (cell.width - layout.width) / 2,
          cell.top + (cell.height - layout.height) / 2,
        ),
        paint: Paint(chosen ? owner.popupChosenColor : owner.popupTextColor),
      );
    }
  }

  /// Draws the years of a decade.
  void _drawYears(DrawingContext context) {
    final area = _gridArea(_yearColumns, _yearRows);
    for (var index = 0; index < _yearsOfDecade; index++) {
      final column = index % _yearColumns;
      final row = index ~/ _yearColumns;
      final cell = Rect.fromLTWH(
        area.left + column * DatePicker.cellWidth,
        area.top + row * DatePicker.cellHeight,
        DatePicker.cellWidth,
        DatePicker.cellHeight,
      );
      final year = _decade + index;
      final chosen = selected != null && selected!.year == year;
      final underKeyboard = focused.year == year;
      if (chosen) {
        context.drawRoundedRect(
          cell.deflate(const EdgeInsets.all(2)),
          4,
          4,
          Paint(owner.popupChosenBackground),
        );
      } else if (underKeyboard) {
        // The year under the keyboard stands out, so the keyboard shows where
        // it is.
        context.drawRoundedRect(
          cell.deflate(const EdgeInsets.all(2)),
          4,
          4,
          Paint(owner.popupMutedColor, opacity: 0.25),
        );
      }
      final layout = textLayout(
        text: '$year',
        fontSize: 11,
        maxWidth: double.infinity,
      );
      if (layout.width <= 0) continue;
      layout.draw(
        context,
        Point(
          cell.left + (cell.width - layout.width) / 2,
          cell.top + (cell.height - layout.height) / 2,
        ),
        paint: Paint(chosen ? owner.popupChosenColor : owner.popupTextColor),
      );
    }
  }

  /// The area of a grid of the cells.
  ///
  /// The grid stands in the middle of the content of the panel and right under
  /// the head of the calendar, so the grid of the months and the grid of the
  /// years take the room of their own rows only.
  Rect _gridArea(int columns, int rows) {
    final content = _content;
    final width = DatePicker.cellWidth * columns;
    final height = DatePicker.cellHeight * rows;
    return Rect.fromLTWH(
      content.left + (content.width - width) / 2,
      content.top + DatePicker.headerHeight,
      width,
      height,
    );
  }

  /// The first day of the grid of the days.
  DateTime _firstDayOfGrid() {
    final first = DateTime(_month.year, _month.month);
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

  /// The day of the month in the month, as far as the month has it.
  DateTime _dayInMonth(DateTime month, int day) {
    final last = DateTime(month.year, month.month + 1, 0).day;
    return DateTime(month.year, month.month, day > last ? last : day);
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    if (args.button != PointerButton.primary) return;
    final content = _content;
    if (args.position.y < content.top + DatePicker.headerHeight) {
      _headerPressed(args);
      return;
    }
    switch (_view) {
      case _CalendarView.days:
        _dayPressed(args);
      case _CalendarView.months:
        _monthPressed(args);
      case _CalendarView.years:
        _yearPressed(args);
    }
  }

  /// A day of the month was pressed.
  void _dayPressed(PointerEventArgs args) {
    final content = _content;
    final top = content.top + DatePicker.headerHeight + DatePicker.weekHeight;
    final column = ((args.position.x - content.left) / DatePicker.cellWidth)
        .floor();
    final row = ((args.position.y - top) / DatePicker.cellHeight).floor();
    if (column < 0 || column >= _daysInWeek) return;
    if (row < 0 || row >= _weeksInMonth) return;
    final day = _firstDayOfGrid().add(
      Duration(days: row * _daysInWeek + column),
    );
    if (day.month != _month.month || day.year != _month.year) {
      // The day belongs to another month, so the calendar goes there.
      onMonthChanged(DateTime(day.year, day.month));
    }
    onDaySelected(DateTime(day.year, day.month, day.day));
  }

  /// A month of the year was pressed.
  void _monthPressed(PointerEventArgs args) {
    final index = _cellAt(args.position, _monthColumns, _monthRows);
    if (index < 0 || index >= 12) return;
    onMonthChanged(DateTime(_month.year, index + 1));
    _show(_CalendarView.days);
  }

  /// A year of the decade was pressed.
  void _yearPressed(PointerEventArgs args) {
    final index = _cellAt(args.position, _yearColumns, _yearRows);
    if (index < 0 || index >= _yearsOfDecade) return;
    onMonthChanged(DateTime(_decade + index, _month.month));
    _show(_CalendarView.months);
  }

  /// The number of the cell of a grid under the position.
  int _cellAt(Point position, int columns, int rows) {
    final area = _gridArea(columns, rows);
    final column = ((position.x - area.left) / DatePicker.cellWidth).floor();
    final row = ((position.y - area.top) / DatePicker.cellHeight).floor();
    if (column < 0 || column >= columns) return -1;
    if (row < 0 || row >= rows) return -1;
    return row * columns + column;
  }

  /// The head of the calendar was pressed: the arrows change the month, and
  /// the name opens the months or the years.
  void _headerPressed(PointerEventArgs args) {
    final content = _content;
    final left = content.left + 10;
    final right = content.right - 10;
    if ((args.position.x - left).abs() <= 12) {
      _step(-1);
      return;
    }
    if ((args.position.x - right).abs() <= 12) {
      _step(1);
      return;
    }
    for (final part in _titleParts()) {
      final view = part.view;
      if (view == null) continue;
      if (!part.area.contains(args.position)) continue;
      _show(view);
      return;
    }
  }

  /// The calendar shows another view.
  ///
  /// The panel measures itself after the view, so the popup of the field takes
  /// the height of the view that it shows.
  void _show(_CalendarView view) {
    if (_view == view) return;
    _view = view;
    invalidateMeasure();
    invalidatePaint();
  }

  /// The arrow of the head changed the month, the year or the decade.
  void _step(int delta) {
    switch (_view) {
      case _CalendarView.days:
        onMonthChanged(DateTime(_month.year, _month.month + delta));
      case _CalendarView.months:
        onMonthChanged(DateTime(_month.year + delta, _month.month));
      case _CalendarView.years:
        onMonthChanged(DateTime(_month.year + 10 * delta, _month.month));
    }
  }

  void _keyDown(Object sender, KeyEventArgs args) {
    if (!isEnabled) return;
    final handled = switch (args.key) {
      'left' => _moveBy(-1, 0),
      'right' => _moveBy(1, 0),
      'up' => _moveBy(0, -1),
      'down' => _moveBy(0, 1),
      'home' => _moveToEdge(fromStart: true),
      'end' => _moveToEdge(fromStart: false),
      'pageup' => _moveByPage(-1, far: args.shiftPressed),
      'pagedown' => _moveByPage(1, far: args.shiftPressed),
      'enter' => _chooseFocused(),
      'space' => _chooseFocused(),
      _ => false,
    };
    if (handled) args.handled = true;
  }

  /// The keyboard moved the focus of the calendar.
  ///
  /// The step of the keys depends on the view: the days move by a day and by
  /// a week, the months by a month and by a row of the grid, and the years by
  /// a year and by a row of the grid.
  bool _moveBy(int columns, int rows) {
    switch (_view) {
      case _CalendarView.days:
        _focusDay(focused.add(Duration(days: columns + rows * _daysInWeek)));
      case _CalendarView.months:
        _focusMonth(columns + rows * _monthColumns);
      case _CalendarView.years:
        _focusYear(columns + rows * _yearColumns);
    }
    return true;
  }

  /// The keyboard moved the focus to the edge of the grid of the view.
  ///
  /// The days move to the edge of their week, the months to the first or the
  /// last month of their year, and the years to the first or the last year of
  /// their decade.
  bool _moveToEdge({required bool fromStart}) {
    switch (_view) {
      case _CalendarView.days:
        final offset =
            (focused.weekday - firstWeekday + _daysInWeek) % _daysInWeek;
        final days = fromStart ? -offset : _daysInWeek - 1 - offset;
        _focusDay(focused.add(Duration(days: days)));
      case _CalendarView.months:
        _focusMonth(fromStart ? 1 - focused.month : 12 - focused.month);
      case _CalendarView.years:
        _focusYear(
          fromStart ? _decade - focused.year : _decade + 9 - focused.year,
        );
    }
    return true;
  }

  /// The keyboard moved the focus by a page.
  ///
  /// The page key moves by the unit of the view: a month in the days, a year
  /// in the months and a decade in the years. The shift key moves by the unit
  /// above it: a year, a decade and a hundred years.
  bool _moveByPage(int direction, {required bool far}) {
    switch (_view) {
      case _CalendarView.days:
        _focusMonth(direction * (far ? 12 : 1));
      case _CalendarView.months:
        _focusYear(direction * (far ? 10 : 1));
      case _CalendarView.years:
        _focusYear(direction * (far ? 100 : 10));
    }
    return true;
  }

  /// The keyboard stood on another month.
  ///
  /// The day of the focus stays the same, as far as the new month has it.
  void _focusMonth(int months) {
    final date = DateTime(focused.year, focused.month + months);
    _focusDay(_dayInMonth(date, focused.day));
  }

  /// The keyboard stood on another year.
  ///
  /// The month and the day of the focus stay the same, as far as the new year
  /// has them.
  void _focusYear(int years) {
    final date = DateTime(focused.year + years, focused.month);
    _focusDay(_dayInMonth(date, focused.day));
  }

  /// The cell under the keyboard was chosen.
  ///
  /// The day is the last step of the calendar: it ends the choice and closes
  /// the popup of the field. The months and the years open the view that
  /// follows them.
  bool _chooseFocused() {
    switch (_view) {
      case _CalendarView.days:
        onDaySelected(DateTime(focused.year, focused.month, focused.day));
      case _CalendarView.months:
        _show(_CalendarView.days);
      case _CalendarView.years:
        _show(_CalendarView.months);
    }
    return true;
  }

  /// The keyboard stands on another day.
  ///
  /// The calendar follows the keyboard to another month.
  void _focusDay(DateTime day) {
    focused = DateTime(day.year, day.month, day.day);
    final target = DateTime(day.year, day.month);
    if (target == _month) return;
    _month = target;
    invalidatePaint();
  }

  @override
  void onUnmounted() {
    releaseTextLayout();
    super.onUnmounted();
  }

  @override
  void onDisposed() => releaseTextLayout();
}
