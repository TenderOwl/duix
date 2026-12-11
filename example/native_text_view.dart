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

    // The document: a heading, a paragraph with a bold part, a quote and an
    // item of a list.
    final builder = DocumentBuilder();
    builder.openBlock(
      BlockTypes.heading,
      attributes: const <String, Object?>{'level': 1},
    );
    builder.write('The document');
    builder.closeBlock();
    builder.openBlock(BlockTypes.paragraph);
    builder.write('A document holds ');
    builder.pushTag('strong', TextStyle(bold: true));
    builder.write('its text');
    builder.popTag();
    builder.write(' and the markup of it.');
    builder.closeBlock();
    builder.openBlock(BlockTypes.quote);
    builder.write('The blocks stand one under another.');
    builder.closeBlock();
    builder.openBlock(
      BlockTypes.listItem,
      attributes: const <String, Object?>{'ordered': false},
    );
    builder.write('The first item of a list');
    builder.closeBlock();

    final document = builder.build();
    final view = TextView(document: document, fontSize: 15)
      ..expandsVertically = true;

    final status = Label(
      text: 'The document has ${document.blocks.length} blocks.',
      fontSize: 14,
      color: const Color(0xFF555555),
    );

    final toolbar = Box(
      orientation: Orientation.horizontal,
      spacing: 8,
      children: [
        Button(
          content: Label(text: 'Bold', fontSize: 14),
          onClick: view.toggleBold,
        ),
        Button(
          content: Label(text: 'Italic', fontSize: 14),
          onClick: view.toggleItalic,
        ),
        Button(
          content: Label(text: 'Underline', fontSize: 14),
          onClick: view.toggleUnderline,
        ),
        Button(
          content: Label(text: 'Heading', fontSize: 14),
          onClick: () => view.setHeadingLevel(1),
        ),
        Button(
          content: Label(text: 'Quote', fontSize: 14),
          onClick: view.toggleQuote,
        ),
        Button(
          content: Label(text: 'List', fontSize: 14),
          onClick: view.toggleBulletList,
        ),
        Button(
          content: Label(text: 'Clear', fontSize: 14),
          onClick: view.removeMarkup,
        ),
      ],
    );

    final root = Box(
      spacing: 12,
      margins: const EdgeInsets.all(24),
      children: [
        Label(text: 'TextView', fontSize: 28),
        Label(
          text:
              'A document holds its text, the markup of it, the blocks of it '
              'and the objects inside it. The control shows the blocks one '
              'under another, and the markup gives the parts of the text their '
              'look.',
          fontSize: 14,
          color: const Color(0xFF555555),
        ),
        toolbar,
        view,
        status,
      ],
    );

    application = Application(host: host);
    window = Window(
      title: 'DUI — TextView',
      width: 760,
      height: 520,
      content: root,
    )..theme = aquaLightTheme;

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The document keeps its blocks and its markup.
      if (document.blocks.length != 4) {
        throw StateError('The document did not keep its blocks.');
      }
      final bold = document.text.indexOf('its text');
      if (bold < 0 || document.styleAt(bold).bold != true) {
        throw StateError('The document did not keep its markup.');
      }
      if (view.contentHeight <= 0) {
        throw StateError('The control did not lay the document out.');
      }

      // The typed text goes into the document.
      view.focus();
      document.buffer.moveCaret(document.text.length);
      window.dispatchTextInput('!');
      window.updateLayout();
      if (!document.text.endsWith('!')) {
        throw StateError('The typed text did not reach the document.');
      }

      // The undo takes the change back.
      window.dispatchKeyDown('z', controlPressed: true);
      window.updateLayout();
      if (document.text.endsWith('!')) {
        throw StateError('The undo did not take the change back.');
      }

      // The command of the control changes the markup of the document.
      document.buffer.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 3,
      );
      view.toggleBold();
      window.updateLayout();
      if (!view.isBold || document.styleAt(0).bold != true) {
        throw StateError('The command of the control did not change the text.');
      }

      // The command of the block changes the kind of the block.
      view.toggleQuote();
      window.updateLayout();
      if (!view.isQuote) {
        throw StateError('The command of the block did not change the kind.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the TextView smoke ended.',
        );
      }
      print('Native TextView smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
