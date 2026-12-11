import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// The fields of a date, of a time and of a color.
///
/// Every field shows its value and opens a popup under itself: the calendar
/// of the date, the list of the hours and the minutes, and the grid of the
/// colors.
Future<void> main(List<String> args) async {
  SdlSkiaHost? host;
  Application? application;
  Window? window;
  final smoke = args.contains('--smoke');

  try {
    host = await SdlSkiaHost.initialize(
      diagnosticsEnabled: args.contains('--diagnostics'),
    );
    application = Application(host: host);

    // The status bar tells what was chosen last.
    final status = StatusBar(text: 'Ready');

    // The field of the date opens the calendar.
    final date = DatePicker(date: DateTime(2026, 12, 12));
    date.addDateChangedHandler((picker) {
      status.text = 'The date is ${picker.date}.';
    });

    // The field of the time opens the list of the hours and the minutes.
    final time = TimePicker(hour: 9, minute: 30);
    time.addTimeChangedHandler((picker) {
      status.text = 'The time is ${picker.valueText}.';
    });

    // The field of the color opens the grid of the colors.
    final color = ColorPicker(selectedColor: const Color(0xFF3584E4));
    color.addColorChangedHandler((picker) {
      status.text = 'The color is ${picker.valueText}.';
    });

    final content = DockPanel(
      children: [
        status,
        StackPanel(
          spacing: 12,
          padding: const EdgeInsets.all(20),
          children: [
            Label(text: 'The fields of a choice', fontSize: 26),
            Label(
              text:
                  'Every field shows its value and opens a popup under itself: '
                  'the calendar of the date, the list of the hours and the '
                  'minutes, and the grid of the colors.',
              fontSize: 13,
              color: const Color(0xFF555555),
            ),
            date,
            time,
            color,
          ],
        ),
      ],
    );
    DockPanel.setDock(status, Dock.bottom);

    window = Window(
      title: 'DUI — The fields of a choice',
      width: 520,
      height: 420,
      content: content,
    )..theme = blueprintTheme(isDark: false);

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The field of the date opens the calendar.
      date.openPicker();
      window.updateLayout();
      if (!date.isPickerOpen) {
        throw StateError('The calendar did not open.');
      }
      final calendar = window.overlay.content;
      if (calendar == null) {
        throw StateError('The calendar did not come.');
      }
      window.dispatchKeyDown('escape');
      if (date.isPickerOpen) {
        throw StateError('The calendar did not close.');
      }

      // The field of the time opens the list.
      time.openPicker();
      window.updateLayout();
      if (!time.isPickerOpen) {
        throw StateError('The list of the time did not open.');
      }
      window.dispatchKeyDown('escape');

      // The field of the color opens the grid.
      color.openPicker();
      window.updateLayout();
      if (!color.isPickerOpen) {
        throw StateError('The grid of the colors did not open.');
      }
      window.dispatchKeyDown('escape');

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the pickers smoke ended.',
        );
      }
      print('Native Pickers smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
