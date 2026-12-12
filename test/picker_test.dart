import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// The texts that the frame of the window holds.
List<String> textsOf(RecordingDrawingContext renderer) => renderer.commands
    .whereType<DrawTextCommand>()
    .map((command) => command.text)
    .toList();

/// The place of the text in the frame of the window.
Point? placeOf(RecordingDrawingContext renderer, String text) {
  for (final command in renderer.commands.whereType<DrawTextCommand>()) {
    if (command.text == text) return command.position;
  }
  return null;
}

/// The place of a day of the calendar under the pointer.
Point dayPosition(UIElement calendar, DateTime day) {
  final first = DateTime(day.year, day.month);
  final offset = (first.weekday - DateTime.monday + 7) % 7;
  final gridStart = first.subtract(Duration(days: offset));
  final index = day.difference(gridStart).inDays;
  final column = index % 7;
  final row = index ~/ 7;
  final left = calendar.bounds.left + DatePicker.popupPadding;
  final top =
      calendar.bounds.top +
      DatePicker.popupPadding +
      DatePicker.headerHeight +
      DatePicker.weekHeight;
  return Point(
    left + column * DatePicker.cellWidth + DatePicker.cellWidth / 2,
    top + row * DatePicker.cellHeight + DatePicker.cellHeight / 2,
  );
}

/// The place of an hour of the list under the pointer.
Point hourPosition(UIElement panel, int hour) {
  final column = hour % TimePicker.columns;
  final row = hour ~/ TimePicker.columns;
  final left = panel.bounds.left + TimePicker.popupPadding;
  final top = panel.bounds.top + TimePicker.popupPadding;
  return Point(
    left + column * TimePicker.cellWidth + TimePicker.cellWidth / 2,
    top + row * TimePicker.cellHeight + TimePicker.cellHeight / 2,
  );
}

/// The place of a minute of the list under the pointer.
Point minutePosition(UIElement panel, int minute) {
  final index = minute ~/ TimePicker.defaultMinuteStep;
  final column = index % TimePicker.columns;
  final row = index ~/ TimePicker.columns;
  final left =
      panel.bounds.left +
      TimePicker.popupPadding +
      TimePicker.cellWidth * TimePicker.columns;
  final top = panel.bounds.top + TimePicker.popupPadding;
  return Point(
    left + column * TimePicker.cellWidth + TimePicker.cellWidth / 2,
    top + row * TimePicker.cellHeight + TimePicker.cellHeight / 2,
  );
}

/// The place of a swatch of the grid under the pointer.
Point swatchPosition(UIElement panel, int index) {
  final column = index % ColorPicker.gridColumns;
  final row = index ~/ ColorPicker.gridColumns;
  final left = panel.bounds.left + ColorPicker.popupPadding;
  final top = panel.bounds.top + ColorPicker.popupPadding;
  return Point(
    left +
        column * (ColorPicker.gridSwatchSize + ColorPicker.gridSwatchGap) +
        ColorPicker.gridSwatchSize / 2,
    top +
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

    test('the arrow of the head changes the month', () async {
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

      final panel = window.overlay.content!;
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(textsOf(renderer), contains('December'));

      // The arrow at the left of the head stands at the edge of the content
      // of the panel.
      window.dispatchPointerDown(
        Point(
          panel.bounds.left + DatePicker.popupPadding + 10,
          panel.bounds.top +
              DatePicker.popupPadding +
              DatePicker.headerHeight / 2,
        ),
      );

      final after = RecordingDrawingContext();
      window.renderFrame(after);
      expect(textsOf(after), contains('November'));
      expect(textsOf(after), isNot(contains('December')));
    });

    test('the name of the month opens the months of the year', () async {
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

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final place = placeOf(renderer, 'December');
      expect(place, isNotNull);

      window.dispatchPointerDown(place!);

      final after = RecordingDrawingContext();
      window.renderFrame(after);
      expect(textsOf(after), contains('Jan'));
      expect(textsOf(after), contains('Dec'));
    });

    test('the year opens the years of a decade', () async {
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

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final place = placeOf(renderer, '2026');
      expect(place, isNotNull);

      window.dispatchPointerDown(place!);

      final after = RecordingDrawingContext();
      window.renderFrame(after);
      expect(textsOf(after), contains('2020'));
      expect(textsOf(after), contains('2029'));
    });

    test('a month of the year opens the days of it', () async {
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

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      window.dispatchPointerDown(placeOf(renderer, 'December')!);

      final months = RecordingDrawingContext();
      window.renderFrame(months);
      window.dispatchPointerDown(placeOf(months, 'Jan')!);

      final after = RecordingDrawingContext();
      window.renderFrame(after);
      expect(textsOf(after), contains('January'));
    });

    test('the keyboard walks through the days and chooses the day', () async {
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

      // The calendar takes the focus, so the keyboard walks through the days.
      expect(window.focusedElement, isNot(same(picker)));

      window.dispatchKeyDown('right');
      window.dispatchKeyDown('down');
      window.dispatchKeyDown('enter');

      expect(picker.date, DateTime(2026, 12, 20));
      expect(picker.isPickerOpen, isFalse);
    });

    test('the page up key moves the calendar to another month', () async {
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

      window.dispatchKeyDown('pageup');

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(textsOf(renderer), contains('November'));
      expect(textsOf(renderer), isNot(contains('December')));
    });

    test('the panel of the calendar is as high as the view it shows', () async {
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

      final days = window.overlay.content!.bounds.height;

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      window.dispatchPointerDown(placeOf(renderer, 'December')!);
      window.updateLayout();

      // The grid of the months takes less room than the grid of the days, so
      // the popup of the field takes less room with it.
      expect(window.overlay.content!.bounds.height, lessThan(days));
    });

    test('the keyboard walks through the months and opens the days', () async {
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

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      window.dispatchPointerDown(placeOf(renderer, 'December')!);
      window.updateLayout();

      // The left key moves the focus to the month before it, and the enter key
      // opens the days of the month under the focus.
      window.dispatchKeyDown('left');
      window.dispatchKeyDown('enter');

      final after = RecordingDrawingContext();
      window.renderFrame(after);
      expect(textsOf(after), contains('November'));
    });

    test('the keyboard walks through the years and opens the months', () async {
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

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      window.dispatchPointerDown(placeOf(renderer, '2026')!);
      window.updateLayout();

      // The right key moves the focus to the year after it, and the enter key
      // opens the months of the year under the focus.
      window.dispatchKeyDown('right');
      window.dispatchKeyDown('enter');

      final after = RecordingDrawingContext();
      window.renderFrame(after);
      expect(textsOf(after), contains('2027'));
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

    test('the list of the hours stands inside the popup', () async {
      final picker = TimePicker(hour: 9, minute: 5);
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(
          padding: const EdgeInsets.all(20),
          children: [picker],
        ),
      );
      await window.show();
      window.updateLayout();
      picker.openPicker();
      window.updateLayout();

      final panel = window.overlay.content!;
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().toList();
      expect(texts, isNotEmpty);
      for (final text in texts) {
        expect(
          text.position.x,
          greaterThanOrEqualTo(panel.bounds.left - 0.5),
          reason: 'the number ${text.text} stands inside the popup',
        );
        expect(
          text.position.x,
          lessThanOrEqualTo(panel.bounds.right + 0.5),
          reason: 'the number ${text.text} stands inside the popup',
        );
      }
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

    test('the popup of the choice stands on a surface', () async {
      final picker = DatePicker(date: DateTime(2026, 12, 12));
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [picker]),
      )..theme = blueprintTheme(isDark: false);
      await window.show();
      window.updateLayout();
      picker.openPicker();
      window.updateLayout();
      // The popup of the theme grows to its full size, and the test looks at
      // the popup at its full size.
      await Future<void>.delayed(const Duration(milliseconds: 300));

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      // The calendar stands on a card of its own: the fill of it and the
      // frame around it.
      final surface = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .where((command) => command.paint.color.value == 0xFFFFFFFF)
          .where((command) => command.rect.height > 100)
          .single;
      final calendar = window.overlay.content!;
      expect(surface.rect.left, closeTo(calendar.bounds.left, 0.0001));
      expect(surface.rect.width, closeTo(calendar.bounds.width, 0.0001));

      final frame = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .where((command) => command.paint.strokeWidth == 1)
          .where((command) => command.rect.height > 100)
          .single;
      expect(frame.paint.color.value, 0x33111418);
    });

    test('the theme paints the popup of the choice', () async {
      final picker = DatePicker(date: DateTime(2026, 12, 12));
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [picker]),
      )..theme = blueprintTheme(isDark: true);
      await window.show();
      window.updateLayout();

      expect(picker.popupBackground, const Color(0xFF2F343C));
      expect(picker.popupTextColor, const Color(0xFFF6F7F9));
      expect(picker.popupChosenBackground, const Color(0xFF3584E4));
    });

    test('the program paints the popup of the choice', () async {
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

      picker.popupBackground = const Color(0xFF00FF00);

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      expect(
        renderer.commands
            .whereType<DrawRoundedRectCommand>()
            .where((command) => command.paint.color.value == 0xFF00FF00)
            .where((command) => command.rect.height > 100),
        isNotEmpty,
      );
    });
  });
}
