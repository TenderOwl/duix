import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// The highlighter of the words of Dart.
///
/// A highlighter is a derived layer: it is computed from the text of a block
/// of code and it is thrown away. The document does not know about it.
final class _DartHighlighter implements SyntaxHighlighter {
  @override
  String get language => 'dart';

  static const _keywords = <String>[
    'void',
    'final',
    'const',
    'class',
    'return',
    'true',
    'false',
  ];

  @override
  List<TextStyleRange> highlight(String text) {
    final ranges = <TextStyleRange>[];
    for (final word in _keywords) {
      var from = 0;
      while (true) {
        final at = text.indexOf(word, from);
        if (at < 0) break;
        ranges.add(
          TextStyleRange(
            start: at,
            end: at + word.length,
            style: TextStyle(color: const Color(0xFFA626A4)),
          ),
        );
        from = at + word.length;
      }
    }
    return ranges;
  }
}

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
    builder.openBlock(BlockTypes.paragraph);
    builder.write('A document holds objects too: ');
    builder.insertEmbed(
      type: 'image',
      attributes: const <String, Object?>{'width': 220.0, 'height': 110.0},
    );
    builder.write(' and the text around them.');
    builder.closeBlock();
    builder.openBlock(
      BlockTypes.code,
      attributes: const <String, Object?>{'language': 'dart'},
    );
    builder.write('void main() { return true; }');
    builder.closeBlock();

    final document = builder.build();
    final view = TextView(document: document, fontSize: 15)
      ..expandsVertically = true
      // The program gives the registry its highlighter of the syntax.
      ..syntaxRegistry = (SyntaxRegistry()..register(_DartHighlighter()))
      // The program draws the box of the object.
      ..embedPainter = (context, embed, rect) {
        context.drawRoundedRect(rect, 6, 6, Paint(const Color(0xFFE4ECF7)));
      }
      // The program gives the object its own widget.
      ..embedBuilder = (embed) =>
          Label(text: embed.type, fontSize: 12, color: const Color(0xFF2F4A68));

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
        Button(
          content: Label(text: 'Object', fontSize: 14),
          onClick: () =>
              view.insertEmbed(type: 'image', width: 180, height: 90),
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
      if (document.blocks.length != 6) {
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

      // The object of the document takes a box of its own size in the text.
      final object = document.embeds.first;
      final box = view.embedRect(object.id);
      if (box == null ||
          (box.width - 220).abs() > 0.5 ||
          (box.height - 110).abs() > 0.5) {
        throw StateError('The object did not take its box in the text.');
      }

      // The control puts an object into the document at the place of the
      // caret.
      document.buffer.moveCaret(document.text.length);
      view.insertEmbed(type: 'image', width: 120, height: 60);
      window.updateLayout();
      if (document.embeds.length != 2) {
        throw StateError('The control did not put the object into the text.');
      }
      if (view.selectedEmbed == null) {
        throw StateError('The control did not choose the object.');
      }

      // The highlight of the syntax is a derived layer: the registry knows the
      // highlighter of the language, and the document knows nothing about it.
      if (view.syntaxRegistry.lookup('dart') == null) {
        throw StateError('The registry did not keep the highlighter.');
      }
      if (document.ranges.any((range) => range.style.color != null)) {
        throw StateError('The highlight of the syntax reached the document.');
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
