import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// A row of the table of the example.
class FileRow {
  FileRow(this.name, this.size, this.kind, {String? path})
    : path = path ?? '/home/user/projects/duix/$name';

  final String name;
  final int size;
  final String kind;
  final String path;
}

/// The table of the files of a folder.
///
/// The table is a list with many columns: the rows come from the model, the
/// columns are given by the program, and a click on the header of a column
/// stands the rows in the order of that column. A click on a row chooses it,
/// and a double click tells about the chosen row. The control with a click
/// chooses many rows at once, the shift with a click extends the choice, the
/// secondary button of the pointer opens the menu of the row under it, and the
/// border between the columns changes the width of the column.
Future<void> main(List<String> args) async {
  final host = await SdlSkiaHost.initialize(
    diagnosticsEnabled: args.contains('--diagnostics'),
  );

  final status = Label(text: 'Nothing is chosen yet.');

  final model = ListModel<FileRow>([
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
        // The cell of the column holds a widget of its own: the table builds
        // it for the rows that it shows and releases it when the row goes
        // away.
        cellBuilder: (row) =>
            Label(text: row.kind, color: const Color(0xFF2D72D2)),
      ),
      DataGridColumn<FileRow>(
        title: 'Size',
        value: (row) => '${row.size} B',
        sortKey: (row) => row.size,
        width: 140,
      ),
      // The last column is wider than the window, so the table scrolls to
      // the sides as well as down.
      DataGridColumn<FileRow>(
        title: 'Path',
        value: (row) => row.path,
        width: 320,
      ),
    ],
  );

  // The table scrolls inside its own area, so the area has a height. The
  // window gives the whole height to its content, and a table that stands in
  // a panel keeps the height that the program gave it.
  grid.maxHeight = 280;

  // Every second row takes a stripe.
  grid.alternatingRowColor = const Color(0x0A000000);

  // The table tells about the chosen row.
  grid.addItemActivatedHandler((row) {
    status.text = 'The chosen row is "${row.name}".';
  });

  // The secondary button of the pointer opens the menu of the row under it.
  // The row is chosen first, the way a table of GTK does it.
  grid.contextMenuBuilder = (grid, item, row) => Menu(
    items: [
      MenuItem(
        text: 'Open',
        onClick: (entry) => status.text = 'The row "${item.name}" is opened.',
      ),
      MenuItem(
        text: 'Rename',
        onClick: (entry) => status.text = 'The row "${item.name}" is renamed.',
      ),
      MenuItem(isSeparator: true),
      MenuItem(
        text: 'Delete',
        onClick: (entry) => status.text = 'The row "${item.name}" is deleted.',
      ),
    ],
  );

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
      if (!grid.isVerticalScrollBarVisible) {
        throw StateError('The table did not show the bar of the scroll.');
      }

      // The columns are wider than the window, so the table scrolls to the
      // sides as well.
      if (!grid.isHorizontalScrollBarVisible) {
        throw StateError('The table did not show the bar of the sides.');
      }
      if (!grid.canScrollHorizontally) {
        throw StateError('The table cannot scroll to the sides.');
      }

      // The cells of the second column hold widgets of their own, and the
      // table built them for the rows that it shows.
      final widgets = grid.logicalChildren.whereType<Label>();
      if (widgets.isEmpty) {
        throw StateError('The table did not build the widgets of the cells.');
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
      grid.scrollTo(vertical: 0);
      window.dispatchMouseWheel(Point(row.left + 10, row.top + 4), deltaY: 1);

      if (grid.verticalOffset != 0) {
        throw StateError(
          'The scroll up at the top of the table moved the rows.',
        );
      }

      // The wheel scrolls the columns to the sides, and the rows stay where
      // they are.
      final path = grid.headerRect(3);
      window.dispatchMouseWheel(Point(row.left + 10, row.top + 4), deltaX: 1);

      if (grid.horizontalOffset <= 0) {
        throw StateError('The wheel did not scroll the columns.');
      }
      if (grid.verticalOffset != 0) {
        throw StateError('The scroll of the columns moved the rows.');
      }
      if (grid.headerRect(3).left >= path.left) {
        throw StateError('The columns did not move to the left.');
      }
      if (grid.selectedItem != chosen) {
        throw StateError('The scroll of the columns took the choice away.');
      }

      // The secondary button of the pointer opens the menu of the row under
      // it, and the row is chosen first.
      final menuRow = grid.rowRect(2);
      window.dispatchPointerDown(
        Point(menuRow.left + 10, menuRow.top + 4),
        button: PointerButton.secondary,
      );
      window.updateLayout();

      if (!grid.isContextMenuOpen) {
        throw StateError('The secondary button did not open the menu.');
      }
      if (grid.selectedRow != 2) {
        throw StateError('The menu did not choose the row under the pointer.');
      }
      grid.closeContextMenu();

      // The control with a click adds the row to the choice, and the shift
      // with a click extends it.
      final manyRow = grid.rowRect(3);
      window.dispatchPointerDown(
        Point(manyRow.left + 10, manyRow.top + 4),
        controlPressed: true,
      );
      window.dispatchPointerUp(
        Point(manyRow.left + 10, manyRow.top + 4),
        controlPressed: true,
      );

      if (grid.selectedRows.length != 2) {
        throw StateError('The control with a click did not add the row.');
      }

      // The control with A chooses every row of the table.
      grid.focus();
      window.dispatchKeyDown('a', controlPressed: true);

      if (grid.selectedRows.length != model.items.length) {
        throw StateError('The control with A did not choose every row.');
      }

      // The border between the columns changes the width of the column.
      final firstHeader = grid.headerRect(0);
      final border = Point(firstHeader.right, firstHeader.top + 4);
      final width = grid.columnWidth(0);
      window.dispatchPointerDown(border);
      window.dispatchPointerMove(Point(border.x + 30, border.y));
      window.dispatchPointerUp(Point(border.x + 30, border.y));

      if (grid.columnWidth(0) <= width) {
        throw StateError('The border did not change the width of the column.');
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
