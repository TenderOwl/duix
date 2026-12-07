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

    // The row the buttons work with.
    var counter = 3;
    final row = Box(
      orientation: Orientation.horizontal,
      spacing: 8,
      margins: const EdgeInsets.symmetric(vertical: 8),
      children: [_tile('One'), _tile('Two'), _tile('Three')],
    );

    final status = Label(
      text: 'The row holds 3 children.',
      fontSize: 14,
      color: const Color(0xFF555555),
    );

    void describe(String action) {
      status.text = '$action The row holds ${row.children.length} children.';
    }

    final controls = Box(
      orientation: Orientation.horizontal,
      spacing: 8,
      children: [
        Button(
          content: Label(text: 'Append', fontSize: 14),
          onClick: () {
            row.append(_tile('Item ${++counter}'));
            describe('A child was appended.');
          },
        ),
        Button(
          content: Label(text: 'Prepend', fontSize: 14),
          onClick: () {
            row.prepend(_tile('Item ${++counter}'));
            describe('A child was prepended.');
          },
        ),
        Button(
          content: Label(text: 'Insert after the first', fontSize: 14),
          onClick: () {
            if (row.children.isEmpty) return;
            row.appendAfter(_tile('Item ${++counter}'), row.children.first);
            describe('A child was inserted after the first one.');
          },
        ),
        Button(
          content: Label(text: 'Remove the last', fontSize: 14),
          onClick: () {
            if (row.children.isEmpty) return;
            row.remove(row.children.last);
            describe('The last child was removed.');
          },
        ),
      ],
    );

    final options = Box(
      orientation: Orientation.horizontal,
      spacing: 8,
      children: [
        Button(
          content: Label(text: 'Move the last first', fontSize: 14),
          onClick: () {
            if (row.children.length < 2) return;
            row.reorderAfter(row.children.last, null);
            describe('The last child was moved to the beginning.');
          },
        ),
        Button(
          content: Label(text: 'Homogeneous', fontSize: 14),
          onClick: () {
            row.homogeneous = !row.homogeneous;
            describe(
              'The row is ${row.homogeneous ? 'homogeneous' : 'not homogeneous'}.',
            );
          },
        ),
        Button(
          content: Label(text: 'Spacing', fontSize: 14),
          onClick: () {
            row.spacing = row.spacing == 8 ? 20 : 8;
            describe('The spacing of the row is ${row.spacing}.');
          },
        ),
      ],
    );

    final root = Box(
      spacing: 12,
      margins: const EdgeInsets.all(24),
      children: [
        Label(text: 'Box', fontSize: 28),
        Label(
          text:
              'A box arranges its children into a single row or a column. '
              'The orientation, the spacing, the homogeneous size and the '
              'margins follow GtkBox of GTK 4, and the children can be '
              'appended, prepended, inserted after a sibling, reordered and '
              'removed.',
          fontSize: 14,
          color: const Color(0xFF555555),
        ),
        row,
        controls,
        options,
        Spacer(),
        status,
      ],
    );

    application = Application(host: host);
    window = Window(title: 'DUI — Box', width: 760, height: 520, content: root)
      ..theme = aquaLightTheme;

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The margins of the box keep its content away from the edges.
      if (root.bounds.left != 24 || root.bounds.top != 24) {
        throw StateError('The margins of the box are not applied.');
      }

      // The children of the row follow one another with the spacing between.
      final tiles = row.children.toList();
      if (tiles.length != 3) {
        throw StateError('The row does not hold three children.');
      }
      if (tiles[1].bounds.left != tiles[0].bounds.right + row.spacing) {
        throw StateError('The spacing of the row is not applied.');
      }

      // A homogeneous row gives every child the same width.
      row.homogeneous = true;
      window.updateLayout();
      final width = tiles[0].bounds.width;
      for (final tile in tiles) {
        if (tile.bounds.width != width) {
          throw StateError('The homogeneous row does not give equal widths.');
        }
      }
      row.homogeneous = false;
      window.updateLayout();

      // The children can be added, inserted, moved and removed.
      final added = _tile('Four');
      row.append(added);
      if (!identical(row.children.last, added)) {
        throw StateError('append did not add the child at the end.');
      }
      final inserted = _tile('Two and a half');
      row.appendAfter(inserted, tiles[1]);
      if (!identical(row.children[2], inserted)) {
        throw StateError(
          'appendAfter did not insert the child after the sibling.',
        );
      }
      row.reorderAfter(added, null);
      if (!identical(row.children.first, added)) {
        throw StateError('reorderAfter did not move the child to the front.');
      }
      row.remove(added);
      if (row.children.length != 4 || row.children.contains(added)) {
        throw StateError('remove did not take the child out of the box.');
      }
      if (added.logicalParent != null) {
        throw StateError('The removed child still belongs to the box.');
      }
      window.updateLayout();

      // The spacer takes the free space and pushes the status to the end.
      if (status.bounds.bottom != root.bounds.bottom) {
        throw StateError('The spacer did not push the status to the end.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the Box smoke ended.',
        );
      }
      print('Native Box smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}

Label _tile(String text) => Label(text: text, fontSize: 15);
