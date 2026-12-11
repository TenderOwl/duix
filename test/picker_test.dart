import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// The place of a day of the calendar under the pointer.
Point dayPosition(UIElement calendar, DateTime day) {
  final first = DateTime(day.year, day.month);
  final offset = (first.weekday - DateTime.monday + 7) % 7;
  final gridStart = first.subtract(Duration(days: offset));
  final index = day.difference(gridStart).inDays;
  final column = index % 7;
  final row = index ~/ 7;
  final top =
      calendar.bounds.top + DatePicker.headerHeight + DatePicker.weekHeight;
  return Point(
    calendar.bounds.left +
        column * DatePicker.cellWidth +
        DatePicker.cellWidth / 2,
    top + row * DatePicker.cellHeight + DatePicker.cellHeight / 2,
  );
}

/// The place of an hour of the list under the pointer.
Point hourPosition(UIElement panel, int hour) {
  final column = hour % TimePicker.columns;
  final row = hour ~/ TimePicker.columns;
  return Point(
    panel.bounds.left +
        column * TimePicker.cellWidth +
        TimePicker.cellWidth / 2,
    panel.bounds.top + row * TimePicker.cellHeight + TimePicker.cellHeight / 2,
  );
}

/// The place of a minute of the list under the pointer.
Point minutePosition(UIElement panel, int minute) {
  final index = minute ~/ TimePicker.defaultMinuteStep;
  final column = index % TimePicker.columns;
  final row = index ~/ TimePicker.columns;
  final left = panel.bounds.left + TimePicker.cellWidth * TimePicker.columns;
  return Point(
    left + column * TimePicker.cellWidth + TimePicker.cellWidth / 2,
    panel.bounds.top + row * TimePicker.cellHeight + TimePicker.cellHeight / 2,
  );
}

/// The place of a swatch of the grid under the pointer.
Point swatchPosition(UIElement panel, int index) {
  final column = index % ColorPicker.gridColumns;
  final row = index ~/ ColorPicker.gridColumns;
  return Point(
    panel.bounds.left +
        column * (ColorPicker.gridSwatchSize + ColorPicker.gridSwatchGap) +
        ColorPicker.gridSwatchSize / 2,
    panel.bounds.top +
        row * (ColorPicker.gridSwatchSize + ColorPicker.gridSwatchGap) +
        ColorPicker.gridSwatchSize / 2,
  );
}

void main() {
  group('DatePicker', () {
    test('the field shows the date', () async {
      final picker = DatePicker(date: DateTime(2026, 12, 12));
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [picker]),
      );
      await window.show();
      window.updateLayout();

      expect(picker.valueText, '2026-12-12');
    });

    test('the program sets the text of the date', () async {
      final picker = DatePicker();
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [picker]),
      );
      await window.show();
      window.updateLayout();

      picker.format = (date) => '${date.day}.${date.month}.${date.year}';

      expect(picker.valueText, isEmpty);

      picker.date = DateTime(2026, 12, 12);

      expect(picker.valueText, '12.12.2026');
    });

    test('the press opens the calendar', () async {
      final picker = DatePicker(date: DateTime(2026, 12, 12));
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [picker]),
      );
      await window.show();
      window.updateLayout();

      final point = Point(
        picker.bounds.left + 10,
        picker.bounds.top + picker.bounds.height / 2,
      );
      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);

      expect(picker.isPickerOpen, isTrue);
      expect(window.overlay.isOpen, isTrue);
    });

    test('a day of the calendar is chosen', () async {
      final picker = DatePicker(date: DateTime(2026, 12, 12));
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [picker]),
      );
      await window.show();
      window.updateLayout();
      picker.openPicker();
      window.updateLayout();

      final calendar = window.overlay.content!;
      final point = dayPosition(calendar, DateTime(2026, 12, 15));
      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);

      expect(picker.date?.day, 15);
      expect(picker.date?.month, 12);
      expect(picker.isPickerOpen, isFalse);
    });

    test('the escape key closes the calendar', () async {
      final picker = DatePicker(date: DateTime(2026, 12, 12));
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [picker]),
      );
      await window.show();
      window.updateLayout();
      picker.openPicker();
      picker.focus();

      window.dispatchKeyDown('escape');

      expect(picker.isPickerOpen, isFalse);
    });
  });

  group('TimePicker', () {
    test('the field shows the time', () async {
      final picker = TimePicker(hour: 9, minute: 5);
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [picker]),
      );
      await window.show();
      window.updateLayout();

      expect(picker.valueText, '09:05');
    });

    test('an hour of the list is chosen', () async {
      final picker = TimePicker(hour: 9, minute: 5);
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [picker]),
      );
      await window.show();
      window.updateLayout();
      picker.openPicker();
      window.updateLayout();

      final panel = window.overlay.content!;
      final point = hourPosition(panel, 7);
      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);

      expect(picker.hour, 7);
      expect(picker.minute, 5);
      // The list stays open: the minute is still to be chosen.
      expect(picker.isPickerOpen, isTrue);
    });

    test('a minute of the list is chosen', () async {
      final picker = TimePicker(hour: 9, minute: 5);
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [picker]),
      );
      await window.show();
      window.updateLayout();
      picker.openPicker();
      window.updateLayout();

      final panel = window.overlay.content!;
      final point = minutePosition(panel, 30);
      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);

      expect(picker.minute, 30);
      expect(picker.valueText, '09:30');
      expect(picker.isPickerOpen, isFalse);
    });
  });

  group('ColorPicker', () {
    test('the field shows the color', () async {
      final picker = ColorPicker(selectedColor: const Color(0xFF3584E4));
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [picker]),
      );
      await window.show();
      window.updateLayout();

      expect(picker.valueText, '#3584e4');
    });

    test('a color of the grid is chosen', () async {
      final picker = ColorPicker(selectedColor: const Color(0xFF3584E4));
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [picker]),
      );
      await window.show();
      window.updateLayout();
      picker.openPicker();
      window.updateLayout();

      final panel = window.overlay.content!;
      final point = swatchPosition(panel, 5);
      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);

      expect(picker.selectedColor, ColorPicker.defaultPalette[5]);
      expect(picker.isPickerOpen, isFalse);
    });

    test('the program hears about the change of the color', () async {
      final changes = <Color>[];
      late final ColorPicker picker;
      picker = ColorPicker()
        ..addValueChangedHandler((field) => changes.add(picker.selectedColor));
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [picker]),
      );
      await window.show();
      window.updateLayout();

      picker.selectedColor = const Color(0xFFFF0000);

      expect(changes, [const Color(0xFFFF0000)]);
    });
  });

  group('PickerField', () {
    test('the field of a choice is painted like a field', () async {
      final picker = DatePicker(date: DateTime(2026, 12, 12));
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [picker]),
      );
      await window.show();
      window.updateLayout();

      expect(picker.bounds.width, greaterThan(0));
      expect(picker.bounds.height, greaterThan(0));
      expect(picker.desiredSize.width, greaterThan(80));
    });

    test('the theme paints the field of a choice', () async {
      final picker = DatePicker(date: DateTime(2026, 12, 12));
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [picker]),
      )..theme = blueprintTheme(isDark: false);
      await window.show();
      window.updateLayout();

      expect(picker.resolvedBackground, const Color(0xFFFFFFFF));
      expect(picker.resolvedColor, const Color(0xFF1C2127));
    });
  });
}
