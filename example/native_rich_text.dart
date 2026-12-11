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
      text: 'No link was opened yet.',
      fontSize: 14,
      color: const Color(0xFF555555),
    );

    final text = RichText(
      fontSize: 16,
      span: const TextSpan(
        text: 'The parts of a text have a look of their own: ',
        children: [
          TextSpan(text: 'bold', bold: true),
          TextSpan(text: ', '),
          TextSpan(text: 'italic', italic: true),
          TextSpan(text: ', '),
          TextSpan(text: 'a color', color: Color(0xFFB00020)),
          TextSpan(text: ' and '),
          TextSpan(
            text: 'a link',
            href: 'https://example.org',
            underline: true,
            color: Color(0xFF0563C1),
          ),
          TextSpan(text: '.'),
        ],
      ),
    );
    text.onLinkActivated = (href) {
      status.text = 'The link "$href" was opened.';
    };

    final root = Box(
      spacing: 12,
      margins: const EdgeInsets.all(24),
      children: [
        Label(text: 'RichText', fontSize: 28),
        Label(
          text:
              'A rich text is a tree of spans: every span holds the text of '
              'its part and the look of that part. A span with a target is a '
              'link, and a click on it opens the link.',
          fontSize: 14,
          color: const Color(0xFF555555),
        ),
        text,
        status,
        Spacer(),
      ],
    );

    application = Application(host: host);
    window = Window(
      title: 'DUI — RichText',
      width: 760,
      height: 420,
      content: root,
    )..theme = aquaLightTheme;

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The parts of the text keep the look they were given.
      if (text.parts.length < 4) {
        throw StateError('The text did not keep the parts of the tree.');
      }
      if (!text.parts.any((part) => part.bold)) {
        throw StateError('The bold part of the text was lost.');
      }
      if (!text.parts.any((part) => part.href != null)) {
        throw StateError('The link of the text was lost.');
      }

      // The link is found by probing the text, so the smoke test does not
      // depend on the metrics of the font.
      Point? link;
      for (var x = text.bounds.left; x < text.bounds.right; x += 2) {
        final point = Point(x, text.bounds.top + 8);
        if (text.linkAt(point) != null) {
          link = point;
          break;
        }
      }
      if (link == null) {
        throw StateError('The link of the text was not found.');
      }
      window.dispatchPointerDown(link);
      window.dispatchPointerUp(link);
      window.updateLayout();

      if (!status.text.contains('example.org')) {
        throw StateError('The link of the text was not opened.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the RichText smoke ended.',
        );
      }
      print('Native RichText smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
