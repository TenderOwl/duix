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
    final clicks = ObservableValue<int>(0);
    final docs = Hyperlink(
      text: 'Read the documentation',
      fontSize: 16,
      onClick: () => clicks.value++,
    );
    final plain = Hyperlink(
      text: 'A link without an underline',
      fontSize: 16,
      isUnderlined: false,
    );
    final disabled = Hyperlink(text: 'A disabled link', fontSize: 16)
      ..isEnabled = false;
    final status = Label(fontSize: 14)
      ..bind(
        Label.textProperty,
        clicks.map((value) => 'The link was pressed $value times').asBinding(),
      );

    application = Application(host: host);
    window = Window(
      title: 'DUI — Hyperlink',
      width: 640,
      height: 360,
      content: StackPanel(
        spacing: 16,
        padding: const EdgeInsets.all(24),
        children: [
          Label(text: 'Hyperlink', fontSize: 28),
          Label(
            text:
                'A link is a text that reacts to a click, to the pointer '
                'and to the keyboard. A theme paints it with the accent '
                'color of its own.',
            fontSize: 16,
            color: const Color(0xFF555555),
          ),
          docs,
          plain,
          disabled,
          status,
          Label(
            text: 'Tab — focus, Space or Enter — activation.',
            fontSize: 13,
            color: const Color(0xFF666666),
          ),
        ],
      ),
    );

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The link sees the pointer and follows it with its own state.
      final position = Point(
        docs.bounds.left + 4,
        docs.bounds.top + docs.bounds.height / 2,
      );
      window.dispatchPointerMove(position);
      if (!docs.isPointerOver) {
        throw StateError('The link did not see the pointer.');
      }

      // The press takes the focus and gives the link its pressed state.
      window.dispatchPointerDown(position);
      if (!docs.isPressed || !docs.isFocused) {
        throw StateError('The link did not take the press and the focus.');
      }

      // The release activates the link.
      window.dispatchPointerUp(position);
      if (clicks.value != 1) {
        throw StateError('The link did not activate on a click.');
      }

      // The keyboard activates the focused link as well.
      window.dispatchKeyDown('enter');
      if (clicks.value != 2) {
        throw StateError('The link did not activate with the keyboard.');
      }

      // The link tells the assistive technology what it is.
      final tree = SemanticsTree.fromElement(docs);
      if (tree.nodeFor(docs)?.role != SemanticsRole.link) {
        throw StateError('The link does not carry the role of a link.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the Hyperlink smoke ended.',
        );
      }
      print('Native Hyperlink smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
