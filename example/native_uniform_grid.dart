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

    final grid = UniformGrid(columns: 4, spacing: 8);
    for (var index = 0; index < 12; index++) {
      grid.children.add(_tile(index));
    }

    final status = Label(
      text: 'The grid holds ${grid.children.length} tiles.',
      fontSize: 14,
      color: const Color(0xFF555555),
    );

    void describe(String action) {
      status.text = '$action The grid holds ${grid.children.length} tiles.';
    }

    final controls = Box(
      orientation: Orientation.horizontal,
      spacing: 8,
      children: [
        for (final count in const [3, 4, 6])
          Button(
            content: Label(text: '$count columns', fontSize: 14),
            onClick: () {
              grid.columns = count;
              describe('The grid has $count columns.');
            },
          ),
        Button(
          content: Label(text: 'Rows', fontSize: 14),
          onClick: () {
            grid.rows = grid.rows == 0 ? 2 : 0;
            describe(
              'The grid has ${grid.rows == 0 ? 'as many rows as it needs' : '${grid.rows} rows'}.',
            );
          },
        ),
      ],
    );

    final root = Box(
      spacing: 12,
      margins: const EdgeInsets.all(24),
      children: [
        Label(text: 'UniformGrid', fontSize: 28),
        Label(
          text:
              'A uniform grid divides its room into equal cells. The columns '
              'and the rows say how many cells there are, a count of zero means '
              'that the grid counts it from the children, and the children '
              'fill the cell they stand in.',
          fontSize: 14,
          color: const Color(0xFF555555),
        ),
        grid,
        controls,
        Spacer(),
        status,
      ],
    );
    grid.maxHeight = 320;

    application = Application(host: host);
    window = Window(
      title: 'DUI — UniformGrid',
      width: 760,
      height: 600,
      content: root,
    )..theme = aquaLightTheme;

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The tiles stand in cells of the same size.
      final first = grid.children[0];
      final second = grid.children[1];
      final fifth = grid.children[4];
      if (first.bounds.width != second.bounds.width) {
        throw StateError('The cells do not have the same width.');
      }
      if (first.bounds.height != fifth.bounds.height) {
        throw StateError('The cells do not have the same height.');
      }
      if (second.bounds.left != first.bounds.right + grid.spacing) {
        throw StateError('The spacing of the grid is not applied.');
      }
      if (fifth.bounds.top != first.bounds.bottom + grid.spacing) {
        throw StateError('The spacing of the grid is not applied.');
      }

      // The number of the columns changes the cells.
      grid.columns = 3;
      window.updateLayout();
      if (second.bounds.left <= first.bounds.left) {
        throw StateError('The grid did not change its cells.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the UniformGrid smoke ended.',
        );
      }
      print('Native UniformGrid smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}

Border _tile(int index) {
  const colors = [
    Color(0xFF3584E4),
    Color(0xFF3A944A),
    Color(0xFFC64600),
    Color(0xFF986A44),
    Color(0xFF7764B8),
    Color(0xFF1C71D8),
  ];
  return Border(
    color: colors[index % colors.length],
    cornerRadius: 8,
    content:
        Label(
            text: '${index + 1}',
            fontSize: 18,
            color: const Color(0xFFFFFFFF),
          )
          ..horizontalAlignment = HorizontalAlignment.center
          ..verticalAlignment = VerticalAlignment.center,
  );
}
