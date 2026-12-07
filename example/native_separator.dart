import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

Future<void> main(List<String> args) async {
  SdlSkiaHost? host;
  Application? application;
  Window? window;
  final smoke = args.contains('--smoke');

  try {
    host = await SdlSkiaHost.initialize(
      diagnosticsEnabled: args.contains('--diagnostics'),
    );
    final horizontal = Separator();
    final vertical = Separator(orientation: Orientation.vertical);

    final left = StackPanel(
      spacing: 10,
      children: [
        Label(text: 'Appearance', fontSize: 16),
        Label(text: 'Theme of the window and its controls.', fontSize: 13),
        Label(text: 'Language of the interface.', fontSize: 13),
      ],
    );
    final right = StackPanel(
      spacing: 10,
      children: [
        Label(text: 'Behaviour', fontSize: 16),
        Label(text: 'What the mouse does with the window.', fontSize: 13),
        Label(text: 'How fast the animations run.', fontSize: 13),
      ],
    );

    Grid.setRow(left, 0);
    Grid.setColumn(left, 0);
    Grid.setRow(vertical, 0);
    Grid.setColumn(vertical, 1);
    Grid.setRow(right, 0);
    Grid.setColumn(right, 2);

    final grid = Grid(
      columns: [
        ColumnDefinition(width: GridLength.star()),
        ColumnDefinition(width: GridLength.pixel(1)),
        ColumnDefinition(width: GridLength.star()),
      ],
      rows: [RowDefinition()],
      columnSpacing: 16,
      children: [left, vertical, right],
    );

    application = Application(host: host);
    window = Window(
      title: 'DUI — Separator',
      width: 640,
      height: 360,
      content: StackPanel(
        spacing: 16,
        padding: const EdgeInsets.all(24),
        children: [
          Label(text: 'Separator', fontSize: 28),
          Label(
            text:
                'The separator draws a thin line between two parts of a '
                'layout. It takes almost no room and only tells the parts '
                'apart.',
            fontSize: 16,
            color: const Color(0xFF555555),
          ),
          grid,
          horizontal,
        ],
      ),
    );

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The horizontal line spans the width of its control.
      if (horizontal.lineStart.x != horizontal.bounds.left ||
          horizontal.lineEnd.x != horizontal.bounds.right) {
        throw StateError('The horizontal line does not span its control.');
      }

      // The vertical line spans the height of its control.
      if (vertical.lineStart.y != vertical.bounds.top ||
          vertical.lineEnd.y != vertical.bounds.bottom) {
        throw StateError('The vertical line does not span its control.');
      }

      for (var frame = 0; frame < 1 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the Separator smoke ended.',
        );
      }
      print('Native Separator smoke passed: 1 frame rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
