import 'dart:async';
import 'dart:convert';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// The mark of the project: a blue disc with two amber eyes.
final _picture = base64.decode(
  'iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAYAAADDPmHLAAACDUlEQVR42u3c4U3DMBSF0WzCFGzY'
  'WZiMCVgg3QCEbCe+uedJ/YvM+05BAjfHYYwxxhjzwPl8fZ8jLxssig2F4ECIDoPoMAgPgvAgCA+C'
  '8CCID4HwIIgPgfAgiA+B+BCID4H4EIgPgfgQiA+B+BCIX41AkGIEQpQjEKEYgADFCCy+HIGlFwOw'
  '8GIEFl2OwJKLAVhwOQLLLQZgseUILLUYwB3fwM/Xx6+v3Ra+43kjAfy1yN0g7HzeqPj/XeTdEFLO'
  'GwFgdJlXLzXpvNsDmLXMq5aadt6q+KuXmnbeYQQAABC3zFVLTTvvMIDUdz8AkxAkx5+91LTzAgAA'
  'AAAMAEj//Q/AIAIAAAAAAAAAAKAPQNp/1PwhaDICAAA40xE4LwDOmwDAhZDrr7JF3gB2JezhAFZe'
  'skz7urUAVl2zXh0q7Rp7zCeAZi3yqndqygdZ6j4ClvqjGgAAAAAAAAAAAAAAAAAA4IF3AgDY9IER'
  'AAAAAAAAAODV++QwCyt/bJylAWBxAHhVPznU4sofG2t5AFhg+4OjLbD8qeGWCIBFNgOAoDw+AABA'
  '0B4fAAAgaI8PAAAQtMcHAAAI2uNDID4AAEBQHx8C8QEAAIL6+BCID4H4EIgPgfgQiA+B+BCID4H4'
  'EIgPgfggCA+B+CAID4H4IAhfDkHZUghKlkJQrhCDQoUYlCgDYdNFKGzQGGOMMU+cN8PNw47Uc6Oe'
  'AAAAAElFTkSuQmCC',
);

Future<void> main(List<String> args) async {
  SdlSkiaHost? host;
  Application? application;
  Window? window;
  final smoke = args.contains('--smoke');

  try {
    host = await SdlSkiaHost.initialize(
      diagnosticsEnabled: args.contains('--diagnostics'),
    );
    final source = PngImageSource(_picture);
    final contain = Image(
      source: source,
      fit: ImageFit.contain,
      name: 'The mark of the project',
    );
    final cover = Image(source: source, fit: ImageFit.cover);
    final fill = Image(source: source, fit: ImageFit.fill);
    final icon = Icon(source: source, size: 24);

    Grid.setRow(contain, 0);
    Grid.setColumn(contain, 0);
    Grid.setRow(cover, 0);
    Grid.setColumn(cover, 1);
    Grid.setRow(fill, 0);
    Grid.setColumn(fill, 2);

    final captions = ['contain', 'cover', 'fill'];
    final captionLabels = <Label>[];
    for (var index = 0; index < captions.length; index++) {
      final label = Label(text: captions[index], fontSize: 13);
      Grid.setRow(label, 1);
      Grid.setColumn(label, index);
      captionLabels.add(label);
    }

    final grid = Grid(
      columns: [
        ColumnDefinition(width: GridLength.pixel(160)),
        ColumnDefinition(width: GridLength.pixel(160)),
        ColumnDefinition(width: GridLength.pixel(160)),
      ],
      rows: [
        RowDefinition(height: GridLength.pixel(110)),
        RowDefinition(height: GridLength.auto),
      ],
      columnSpacing: 16,
      rowSpacing: 8,
      children: [contain, cover, fill, ...captionLabels],
    );

    application = Application(host: host);
    window = Window(
      title: 'DUI — Image',
      width: 640,
      height: 360,
      content: StackPanel(
        spacing: 16,
        padding: const EdgeInsets.all(24),
        children: [
          Label(text: 'Image', fontSize: 28),
          Label(
            text: 'A picture comes from the bytes of a PNG or from a picture '
                'that is already decoded. The fit decides how the picture '
                'fills its box.',
            fontSize: 16,
            color: const Color(0xFF555555),
          ),
          StackPanel(
            orientation: Orientation.horizontal,
            spacing: 12,
            children: [
              icon,
              Label(text: 'An icon is a small picture.', fontSize: 16),
            ],
          ),
          grid,
        ],
      ),
    );

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The backend of the window decodes the bytes of the PNG.
      if (contain.picture == null) {
        throw StateError('The picture was not decoded by the backend.');
      }

      // The picture keeps its proportions and stands in the middle of its
      // cell, so it is as high as the cell and narrower than the cell.
      final rect = contain.pictureRect;
      if (rect.height != 110 || rect.width != 110) {
        throw StateError('The picture does not keep its proportions.');
      }
      if (rect.left <= contain.bounds.left ||
          rect.right >= contain.bounds.right) {
        throw StateError(
            'The picture does not stand in the middle of its box.');
      }

      // The icon is a small picture in a square.
      if (icon.bounds.width != 24 || icon.bounds.height != 24) {
        throw StateError('The icon does not stand in a square.');
      }

      for (var frame = 0; frame < 1 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the Image smoke ended.',
        );
      }
      print('Native Image smoke passed: 1 frame rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
