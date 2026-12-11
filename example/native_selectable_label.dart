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

    const text =
        'The text of this label can be chosen with the pointer and copied '
        'with Ctrl+C. The choice of the text is a part of the text itself, '
        'so it stands where the words stand.';

    final status = Label(
      text: 'Nothing is chosen yet.',
      fontSize: 14,
      color: const Color(0xFF555555),
    );

    final label = SelectableLabel(text: text, fontSize: 16);
    label.onSelectionChanged = () {
      final chosen = label.selectedText;
      status.text = chosen.isEmpty ? 'Nothing is chosen.' : 'Chosen: "$chosen"';
    };

    final root = Box(
      spacing: 12,
      margins: const EdgeInsets.all(24),
      children: [
        Label(text: 'SelectableLabel', fontSize: 28),
        Label(
          text:
              'A selectable label shows a text that can be chosen with the '
              'pointer and copied into the clipboard. The label takes the '
              'focus when the pointer chooses a part of the text, so the '
              'keyboard reaches it: Ctrl+A chooses the whole text and Ctrl+C '
              'puts the chosen text into the clipboard.',
          fontSize: 14,
          color: const Color(0xFF555555),
        ),
        label,
        status,
        Spacer(),
      ],
    );

    application = Application(host: host);
    window = Window(
      title: 'DUI — SelectableLabel',
      width: 760,
      height: 420,
      content: root,
    )..theme = aquaLightTheme;

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The pointer chooses a part of the text.
      final start = Point(label.bounds.left + 8, label.bounds.top + 8);
      final end = Point(label.bounds.left + 120, label.bounds.top + 8);
      window.dispatchPointerDown(start);
      window.dispatchPointerMove(end);
      window.dispatchPointerUp(end);
      window.updateLayout();

      if (!label.isFocused) {
        throw StateError('The label did not take the focus.');
      }
      final chosen = label.selectedText;
      if (chosen.isEmpty) {
        throw StateError('The pointer did not choose a part of the text.');
      }
      if (!text.contains(chosen)) {
        throw StateError('The chosen text is not a part of the text.');
      }

      // The whole text is chosen with the shortcut.
      window.dispatchKeyDown('a', controlPressed: true);
      if (label.selectedText != text) {
        throw StateError('The whole text was not chosen.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the SelectableLabel smoke ended.',
        );
      }
      print('Native SelectableLabel smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
