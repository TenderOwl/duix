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
    final status = Label(
      text: 'The button stands at the bottom of the window.',
      fontSize: 14,
      color: const Color(0xFF555555),
    );
    final button = Button(
      content: Label(text: 'Close', fontSize: 14),
      onClick: () => status.text = 'The button was pressed.',
    );

    final panel = StackPanel(
      spacing: 16,
      padding: const EdgeInsets.all(24),
      children: [
        Label(text: 'Spacer', fontSize: 28),
        Label(
          text:
              'The spacer takes no space of its own and asks the container '
              'for the space that is left over. A stack panel shares that '
              'space between the spacers it holds, so the children that '
              'follow a spacer stand at the far end of the panel.',
          fontSize: 16,
          color: const Color(0xFF555555),
        ),
        Spacer(),
        status,
        button,
      ],
    );

    application = Application(host: host);
    window = Window(
      title: 'DUI — Spacer',
      width: 640,
      height: 380,
      content: panel,
    );

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The spacer takes the free space and pushes the last child to the
      // bottom of the window.
      final spacer = panel.children.whereType<Spacer>().single;
      if (spacer.bounds.height <= 0) {
        throw StateError('The spacer did not take the free space.');
      }
      if (button.bounds.bottom != panel.bounds.bottom - panel.padding.bottom) {
        throw StateError(
          'The child that follows the spacer is not at the end of the panel.',
        );
      }

      for (var frame = 0; frame < 1 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the Spacer smoke ended.',
        );
      }
      print('Native Spacer smoke passed: 1 frame rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
