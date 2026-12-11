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

    final board = Border(
      color: const Color(0xFFE8EDF7),
      cornerRadius: 12,
      borderColor: const Color(0xFFB9C6DE),
      borderWidth: 1,
    );

    final title = Label(text: 'Canvas', fontSize: 24);
    final note = Label(
      text: 'Every child of a canvas stands at its own point.',
      fontSize: 14,
      color: const Color(0xFF444444),
    );
    final badge = Border(
      color: const Color(0xFF3584E4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      cornerRadius: 10,
      content: Label(
        text: 'Move me',
        fontSize: 14,
        color: const Color(0xFFFFFFFF),
      ),
    );

    final canvas = Canvas(children: [board, title, note, badge]);
    Canvas.put(board, left: 0, top: 0);
    Canvas.setWidth(board, 560);
    Canvas.setHeight(board, 260);
    Canvas.put(title, left: 24, top: 24);
    Canvas.put(note, left: 24, top: 64);
    Canvas.put(badge, left: 24, top: 110);

    var step = 0.0;

    final controls = Box(
      orientation: Orientation.horizontal,
      spacing: 8,
      children: [
        Button(
          content: Label(text: 'Move to the right', fontSize: 14),
          onClick: () {
            step += 24;
            Canvas.setLeft(badge, 24 + step);
          },
        ),
        Button(
          content: Label(text: 'Move down', fontSize: 14),
          onClick: () {
            step += 24;
            Canvas.setTop(badge, 110 + step);
          },
        ),
        Button(
          content: Label(text: 'Back to the start', fontSize: 14),
          onClick: () {
            step = 0;
            Canvas.put(badge, left: 24, top: 110);
          },
        ),
      ],
    );

    final root = Box(
      spacing: 12,
      margins: const EdgeInsets.all(24),
      children: [
        Label(text: 'Canvas', fontSize: 28),
        Label(
          text:
              'A canvas places its children by their own coordinates, the way '
              'the Fixed of GTK does. The left and the top say where a child '
              'stands, the width and the height say how big it is, and a child '
              'without a size keeps the size it asks for.',
          fontSize: 14,
          color: const Color(0xFF555555),
        ),
        canvas,
        controls,
        Spacer(),
      ],
    );

    application = Application(host: host);
    window = Window(
      title: 'DUI — Canvas',
      width: 720,
      height: 560,
      content: root,
    )..theme = aquaLightTheme;

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The children stand at the points the program gave them.
      if (title.bounds.left != canvas.bounds.left + 24 ||
          title.bounds.top != canvas.bounds.top + 24) {
        throw StateError('The title does not stand at its own point.');
      }
      if (badge.bounds.left != canvas.bounds.left + 24 ||
          badge.bounds.top != canvas.bounds.top + 110) {
        throw StateError('The badge does not stand at its own point.');
      }
      if (board.bounds.width != 560 || board.bounds.height != 260) {
        throw StateError('The board does not have the size it was given.');
      }

      // The child moves to another point when the program says so.
      Canvas.setLeft(badge, 120);
      window.updateLayout();
      if (badge.bounds.left != canvas.bounds.left + 120) {
        throw StateError('The badge did not move to its new point.');
      }

      // The canvas measures the box of its children.
      if (canvas.desiredSize.width < 560 || canvas.desiredSize.height < 260) {
        throw StateError('The canvas did not measure the box of its children.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the Canvas smoke ended.',
        );
      }
      print('Native Canvas smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
