import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// A row of the table of the example.
class FileRow {
  const FileRow(this.name, this.size, this.kind);

  final String name;
  final int size;
  final String kind;
}

/// The table of the files of a folder.
///
/// The table is a list with many columns: the rows come from the model, the
/// columns are given by the program, and a click on the header of a column
/// stands the rows in the order of that column. A click on a row chooses it,
/// and a double click tells about the chosen row.
Future<void> main(List<String> args) async {
  final host = await SdlSkiaHost.initialize(
    diagnosticsEnabled: args.contains('--diagnostics'),
  );

  final status = Label(text: 'Nothing is chosen yet.');

  final model = ListModel<FileRow>(const [
    FileRow('notes.txt', 2048, 'text'),
    FileRow('image.png', 51200, 'image'),
    FileRow('build.dart', 4096, 'code'),
    FileRow('readme.md', 1024, 'text'),
    FileRow('main.c', 24576, 'code'),
    FileRow('photo.jpg', 1048576, 'image'),
    FileRow('data.csv', 512, 'text'),
    FileRow('lib.dart', 8192, 'code'),
    FileRow('logo.svg', 3072, 'image'),
    FileRow('test.dart', 2048, 'code'),
    FileRow('config.yaml', 640, 'text'),
    FileRow('sound.wav', 262144, 'image'),
  ]);

  final grid = DataGrid<FileRow>(
    model: model,
    columns: [
      DataGridColumn<FileRow>(
        title: 'Name',
        value: (row) => row.name,
        sortKey: (row) => row.name,
        width: 220,
      ),
      DataGridColumn<FileRow>(
        title: 'Kind',
        value: (row) => row.kind,
        sortKey: (row) => row.kind,
        width: 100,
      ),
      DataGridColumn<FileRow>(
        title: 'Size',
        value: (row) => '${row.size} B',
        sortKey: (row) => row.size,
        width: 140,
      ),
    ],
  );

  // The table scrolls inside its own area, so the area has a height. The
  // window gives the whole height to its content, and a table that stands in
  // a panel keeps the height that the program gave it.
  grid.maxHeight = 280;

  // The table tells about the chosen row.
  grid.addItemActivatedHandler((row) {
    status.text = 'The chosen row is "${row.name}".';
  });

  final window = Window(
    title: 'DUI — таблица',
    width: 640,
    height: 400,
    content: StackPanel(
      spacing: 12,
      padding: const EdgeInsets.all(24),
      children: [grid, status],
    ),
  );

  // The theme of the window paints the table.
  window.theme = blueprintLightTheme;

  try {
    if (args.contains('--smoke')) {
      await host.showWindow(window);
      window.updateLayout();

      // The theme painted the table.
      if (grid.labelColor.normal != const Color(0xFF1C2127)) {
        throw StateError('The theme did not reach the table.');
      }
      if (grid.sortIndicatorColor != const Color(0xFF2D72D2)) {
        throw StateError('The theme did not reach the mark of the sort.');
      }

      // A click on the header of a column stands the rows in its order.
      final header = grid.headerRect(2);
      if (header == Rect.zero) {
        throw StateError('The header of the column has no place.');
      }
      final onHeader = Point(header.left + 4, header.top + 4);
      window.dispatchPointerDown(onHeader);
      window.dispatchPointerUp(onHeader);

      if (grid.sortDirection != DataGridSortDirection.ascending) {
        throw StateError('The click did not sort the rows.');
      }
      final smallest = model.items
          .map((row) => row.size)
          .reduce((first, second) => first < second ? first : second);
      if (grid.items.first.size != smallest) {
        throw StateError('The rows did not stand in the order of the column.');
      }

      // A click on a row chooses it.
      final row = grid.rowRect(1);
      final onRow = Point(row.left + 10, row.top + 4);
      window.dispatchPointerDown(onRow);
      window.dispatchPointerUp(onRow);

      if (grid.selectedRow != 1) {
        throw StateError('The click did not choose the row.');
      }

      // The table has more rows than it can show, so it scrolls.
      if (!grid.isScrollBarVisible) {
        throw StateError('The table did not show the bar of the scroll.');
      }

      // The wheel scrolls the rows, and the chosen row stays chosen.
      final chosen = grid.selectedItem;
      window.dispatchMouseWheel(Point(row.left + 10, row.top + 4), deltaY: -1);

      if (grid.verticalOffset <= 0) {
        throw StateError('The wheel did not scroll the rows.');
      }
      if (grid.selectedItem != chosen) {
        throw StateError('The scroll of the rows took the choice away.');
      }

      // The scroll up at the top of the table does nothing.
      grid.scrollTo(0);
      window.dispatchMouseWheel(Point(row.left + 10, row.top + 4), deltaY: 1);

      if (grid.verticalOffset != 0) {
        throw StateError(
          'The scroll up at the top of the table moved the rows.',
        );
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      print('Native data grid smoke passed: 3 frames rendered.');
    } else {
      await host.runWindow(window);
    }
  } finally {
    host.dispose();
  }
}
