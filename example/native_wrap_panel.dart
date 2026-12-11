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

    var counter = 6;
    final panel = WrapPanel(
      spacing: 10,
      lineSpacing: 10,
      children: List.generate(counter, (index) => _tile('Tile ${index + 1}')),
    );

    final status = Label(
      text: 'The panel holds ${panel.children.length} tiles.',
      fontSize: 14,
      color: const Color(0xFF555555),
    );

    void describe(String action) {
      status.text = '$action The panel holds ${panel.children.length} tiles.';
    }

    final controls = Box(
      orientation: Orientation.horizontal,
      spacing: 8,
      children: [
        Button(
          content: Label(text: 'Add a tile', fontSize: 14),
          onClick: () {
            counter++;
            panel.children.add(_tile('Tile $counter'));
            describe('A tile was added.');
          },
        ),
        Button(
          content: Label(text: 'Remove the last', fontSize: 14),
          onClick: () {
            if (panel.children.isEmpty) return;
            panel.children.removeAt(panel.children.length - 1);
            describe('The last tile was removed.');
          },
        ),
        Button(
          content: Label(text: 'Orientation', fontSize: 14),
          onClick: () {
            panel.orientation = panel.orientation == Orientation.horizontal
                ? Orientation.vertical
                : Orientation.horizontal;
            describe(
              'The panel is ${panel.orientation == Orientation.horizontal ? 'horizontal' : 'vertical'}.',
            );
          },
        ),
        Button(
          content: Label(text: 'Spacing', fontSize: 14),
          onClick: () {
            panel.spacing = panel.spacing == 10 ? 24 : 10;
            describe('The spacing of the panel is ${panel.spacing}.');
          },
        ),
      ],
    );

    final root = Box(
      spacing: 12,
      margins: const EdgeInsets.all(24),
      children: [
        Label(text: 'WrapPanel', fontSize: 28),
        Label(
          text:
              'A wrap panel arranges its children into lines. The children '
              'stand in a row, and a new line starts when the next child does '
              'not fit into the line. The orientation, the spacing between the '
              'children and the spacing between the lines follow the WrapBox '
              'of libadwaita.',
          fontSize: 14,
          color: const Color(0xFF555555),
        ),
        panel,
        controls,
        Spacer(),
        status,
      ],
    );

    application = Application(host: host);
    window = Window(
      title: 'DUI — WrapPanel',
      width: 760,
      height: 520,
      content: root,
    )..theme = aquaLightTheme;

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The tiles do not fit into one line, so they stand in several lines.
      final lines = _linesOf(panel);
      if (lines.length < 2) {
        throw StateError('The tiles did not wrap into more than one line.');
      }

      // The tiles of a line follow one another with the spacing between.
      final firstLine = lines.first;
      for (var index = 1; index < firstLine.length; index++) {
        final previous = firstLine[index - 1];
        final current = firstLine[index];
        if (current.bounds.left != previous.bounds.right + panel.spacing) {
          throw StateError('The spacing of the panel is not applied.');
        }
      }

      // A vertical panel puts the tiles into columns.
      panel.orientation = Orientation.vertical;
      window.updateLayout();
      if (_linesOf(panel).length < 2) {
        throw StateError('The vertical panel did not wrap into columns.');
      }
      panel.orientation = Orientation.horizontal;
      window.updateLayout();

      // The tiles can be added and taken out.
      final added = _tile('Another one');
      panel.children.add(added);
      if (!identical(panel.children.last, added)) {
        throw StateError('The tile was not added to the panel.');
      }
      panel.children.removeAt(panel.children.length - 1);
      if (panel.children.contains(added)) {
        throw StateError('The tile was not taken out of the panel.');
      }
      window.updateLayout();

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the WrapPanel smoke ended.',
        );
      }
      print('Native WrapPanel smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}

Label _tile(String text) => Label(text: text, fontSize: 15)..minWidth = 120;

/// The tiles of the panel split into the lines they stand in.
List<List<UIElement>> _linesOf(WrapPanel panel) {
  final lines = <List<UIElement>>[];
  var top = double.nan;
  for (final child in panel.children) {
    if (!child.isVisible) continue;
    if (child.bounds.top != top) {
      top = child.bounds.top;
      lines.add([child]);
      continue;
    }
    lines.last.add(child);
  }
  return lines;
}
