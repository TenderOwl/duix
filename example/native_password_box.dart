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

    final box = PasswordBox();
    final plain = TextBox();
    final status = Label(
      text: 'The field holds nothing yet.',
      fontSize: 14,
      color: const Color(0xFF555555),
    );

    void describe() {
      final length = box.text.length;
      status.text = length == 0
          ? 'The field holds nothing yet.'
          : 'The field holds $length characters.';
    }

    box.addPropertyListener((event) {
      if (identical(event.property, TextBox.textProperty)) describe();
    });

    final controls = Box(
      orientation: Orientation.horizontal,
      spacing: 8,
      children: [
        Button(
          content: Label(text: 'Show the text', fontSize: 14),
          onClick: () {
            box.mask = box.mask == null ? PasswordBox.defaultMask : null;
          },
        ),
        Button(
          content: Label(text: 'Clear', fontSize: 14),
          onClick: () {
            box.text = '';
            describe();
          },
        ),
      ],
    );

    final root = Box(
      spacing: 12,
      margins: const EdgeInsets.all(24),
      children: [
        Label(text: 'PasswordBox', fontSize: 28),
        Label(
          text:
              'A password box is a field of text that hides its text: the field '
              'shows a mask instead of the characters, and the caret and the '
              'choice stand where the characters stand. The text itself stays '
              'in the control, and the mask never reaches the tree of the '
              'semantics, so the text of the field does not reach a screen '
              'reader either.',
          fontSize: 14,
          color: const Color(0xFF555555),
        ),
        Label(text: 'A field of a password:', fontSize: 14),
        box,
        Label(text: 'An ordinary field:', fontSize: 14),
        plain,
        controls,
        Spacer(),
        status,
      ],
    );

    application = Application(host: host);
    window = Window(
      title: 'DUI — PasswordBox',
      width: 720,
      height: 480,
      content: root,
    )..theme = aquaLightTheme;

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The text goes into the field, and the field keeps it.
      box.focus();
      window.dispatchTextInput('secret');
      window.updateLayout();

      if (box.text != 'secret') {
        throw StateError('The field did not keep the text.');
      }

      // The text of the field does not reach the tree of the semantics.
      if (box.semanticsValue.contains('secret')) {
        throw StateError('The tree of the semantics tells the text.');
      }

      // The mask stands where the characters stand, so the caret keeps its
      // place.
      if (box.mask != PasswordBox.defaultMask) {
        throw StateError('The field does not hide its text.');
      }
      if (box.layoutForRender(box.displayText).caretRect(6).left <= 0) {
        throw StateError('The caret does not stand where the characters do.');
      }

      // The field can show its text, and it hides it again.
      box.mask = null;
      window.updateLayout();
      if (box.layoutForRender(box.displayText).width <= 0) {
        throw StateError('The field does not show its text.');
      }
      box.mask = PasswordBox.defaultMask;
      window.updateLayout();

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the PasswordBox smoke ended.',
        );
      }
      print('Native PasswordBox smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
