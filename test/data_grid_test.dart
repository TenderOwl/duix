import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// A row of the table of the tests.
class _Row {
  const _Row(this.name, this.size);

  final String name;
  final int size;
}

/// The columns of the table of the tests.
List<DataGridColumn<_Row>> _columns() => [
  DataGridColumn<_Row>(
    title: 'Name',
    value: (row) => row.name,
    sortKey: (row) => row.name,
    width: 120,
  ),
  DataGridColumn<_Row>(
    title: 'Size',
    value: (row) => '${row.size}',
    sortKey: (row) => row.size,
    width: 80,
  ),
];

/// The table of the tests with three rows.
({DataGrid<_Row> grid, ListModel<_Row> model}) _table() {
  final model = ListModel<_Row>(const [
    _Row('gamma', 20),
    _Row('alpha', 30),
    _Row('beta', 10),
  ]);
  final grid = DataGrid<_Row>(model: model, columns: _columns());
  return (grid: grid, model: model);
}

/// The table of the tests with the given number of rows.
({DataGrid<_Row> grid, ListModel<_Row> model}) _tableOf(int count) {
  final model = ListModel<_Row>([
    for (var index = 0; index < count; index++)
      _Row('row-$index', count - index),
  ]);
  final grid = DataGrid<_Row>(model: model, columns: _columns());
  return (grid: grid, model: model);
}

/// The columns of the table of the tests that do not fit in the window.
List<DataGridColumn<_Row>> _wideColumns() => [
  DataGridColumn<_Row>(
    title: 'Name',
    value: (row) => row.name,
    sortKey: (row) => row.name,
    width: 300,
  ),
  DataGridColumn<_Row>(
    title: 'Size',
    value: (row) => '${row.size}',
    sortKey: (row) => row.size,
    width: 280,
  ),
];

/// The table of the tests with wide columns.
({DataGrid<_Row> grid, ListModel<_Row> model}) _wideTableOf(int count) {
  final model = ListModel<_Row>([
    for (var index = 0; index < count; index++)
      _Row('row-$index', count - index),
  ]);
  final grid = DataGrid<_Row>(model: model, columns: _wideColumns());
  return (grid: grid, model: model);
}

/// The table of the tests with a widget in the cells of the second column.
({DataGrid<_Row> grid, ListModel<_Row> model}) _tableWithWidgetsOf(int count) {
  final model = ListModel<_Row>([
    for (var index = 0; index < count; index++)
      _Row('row-$index', count - index),
  ]);
  final grid = DataGrid<_Row>(
    model: model,
    columns: [
      DataGridColumn<_Row>(
        title: 'Name',
        value: (row) => row.name,
        sortKey: (row) => row.name,
        width: 120,
      ),
      DataGridColumn<_Row>(
        title: 'Size',
        value: (row) => '${row.size}',
        sortKey: (row) => row.size,
        width: 80,
        cellBuilder: (row) => Label(text: 'size ${row.size}'),
      ),
    ],
  );
  return (grid: grid, model: model);
}

/// The texts that the renderer has drawn.
List<String> _textsOf(RecordingDrawingContext renderer) => renderer.commands
    .whereType<DrawTextCommand>()
    .map((command) => command.text)
    .toList();

/// Clicks on the header of a column.
void _clickHeader(DataGrid<_Row> grid, Window window, int column) {
  final rect = grid.headerRect(column);
  final position = Point(rect.left + 4, rect.top + 4);
  window.dispatchPointerDown(position);
  window.dispatchPointerUp(position);
}

/// Clicks on a row of the table.
void _clickRow(DataGrid<_Row> grid, Window window, int row) {
  final rect = grid.rowRect(row);
  final position = Point(rect.left + 10, rect.top + 4);
  window.dispatchPointerDown(position);
  window.dispatchPointerUp(position);
}

/// Clicks on a row of the table with the given keys held down.
void _clickRowWith(
  DataGrid<_Row> grid,
  Window window,
  int row, {
  bool controlPressed = false,
  bool shiftPressed = false,
}) {
  final rect = grid.rowRect(row);
  final position = Point(rect.left + 10, rect.top + 4);
  window.dispatchPointerDown(
    position,
    controlPressed: controlPressed,
    shiftPressed: shiftPressed,
  );
  window.dispatchPointerUp(
    position,
    controlPressed: controlPressed,
    shiftPressed: shiftPressed,
  );
}

void main() {
  group('The table', () {
    test('the table shows the titles of the columns and the cells', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final texts = _textsOf(renderer);

      expect(texts, contains('Name'));
      expect(texts, contains('Size'));
      expect(texts, contains('gamma'));
      expect(texts, contains('30'));
    });

    test('the table shows the rows of the filter model', () async {
      final model = ListModel<_Row>(const [
        _Row('gamma', 20),
        _Row('alpha', 30),
      ]);
      final filter = FilterModel<_Row>(
        model,
        filter: (row) => row.name.startsWith('g'),
      );
      final grid = DataGrid<_Row>(
        model: model,
        filterModel: filter,
        columns: _columns(),
      );
      final window = Window(width: 400, height: 200, content: grid);
      await window.show();
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final texts = _textsOf(renderer);

      expect(texts, contains('gamma'));
      expect(texts, isNot(contains('alpha')));
    });

    test('a click on the header of a column sorts the rows', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      _clickHeader(table.grid, window, 1);

      expect(table.grid.sortDirection, DataGridSortDirection.ascending);
      expect(table.grid.sortColumnIndex, 1);
      expect(table.grid.items.map((row) => row.size), [10, 20, 30]);
    });

    test(
      'the second click on the same header turns the order around',
      () async {
        final table = _table();
        final window = Window(width: 400, height: 200, content: table.grid);
        await window.show();
        window.updateLayout();

        _clickHeader(table.grid, window, 1);
        _clickHeader(table.grid, window, 1);

        expect(table.grid.sortDirection, DataGridSortDirection.descending);
        expect(table.grid.items.map((row) => row.size), [30, 20, 10]);
      },
    );

    test('the mark of the sort is drawn', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();
      _clickHeader(table.grid, window, 1);

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final paths = renderer.commands.whereType<DrawPathCommand>();
      expect(paths, isNotEmpty);
    });

    test('a column without a key of the sort does not sort the rows', () async {
      final model = ListModel<_Row>(const [
        _Row('gamma', 20),
        _Row('alpha', 30),
      ]);
      final grid = DataGrid<_Row>(
        model: model,
        columns: [
          DataGridColumn<_Row>(title: 'Name', value: (row) => row.name),
        ],
      );
      final window = Window(width: 400, height: 200, content: grid);
      await window.show();
      window.updateLayout();

      _clickHeader(grid, window, 0);

      expect(grid.sortDirection, DataGridSortDirection.none);
      expect(grid.items.map((row) => row.name), ['gamma', 'alpha']);
    });

    test('the listener hears about the change of the sort', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      final changes = <(int, DataGridSortDirection)>[];
      table.grid.addSortChangedListener((column, direction) {
        changes.add((column, direction));
      });

      _clickHeader(table.grid, window, 0);

      expect(changes, hasLength(1));
      expect(changes.first.$1, 0);
      expect(changes.first.$2, DataGridSortDirection.ascending);
    });

    test('a click on a row chooses it', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      _clickRow(table.grid, window, 1);

      expect(table.grid.selectedRow, 1);
      expect(table.grid.selectedItem?.name, 'alpha');
    });

    test('the arrows move the choice', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();
      table.grid.focus();

      window.dispatchKeyDown('down');
      expect(table.grid.selectedRow, 0);

      window.dispatchKeyDown('down');
      expect(table.grid.selectedRow, 1);

      window.dispatchKeyDown('up');
      expect(table.grid.selectedRow, 0);

      window.dispatchKeyDown('end');
      expect(table.grid.selectedRow, 2);

      window.dispatchKeyDown('home');
      expect(table.grid.selectedRow, 0);
    });

    test('the arrows walk the rows in the order of the sort', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();
      table.grid.focus();

      _clickHeader(table.grid, window, 1);
      table.grid.focus();
      window.dispatchKeyDown('end');

      expect(table.grid.selectedItem?.size, 30);
    });

    test('the chosen row stays chosen when the table is sorted', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      _clickRow(table.grid, window, 0);
      expect(table.grid.selectedItem?.name, 'gamma');

      _clickHeader(table.grid, window, 0);

      expect(table.grid.selectedItem?.name, 'gamma');
      expect(table.grid.selectedRow, 2);
    });

    test('the table follows the model when the rows change', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      table.model.add(const _Row('delta', 40));

      expect(table.grid.rowCount, 4);
      expect(table.grid.items.last.name, 'delta');
    });

    test('the table measures itself by its rows', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      final before = table.grid.measure(
        const Size(double.infinity, double.infinity),
      );
      expect(before.height, table.grid.headerHeight + 3 * table.grid.rowHeight);

      table.model.add(const _Row('delta', 40));

      final after = table.grid.measure(
        const Size(double.infinity, double.infinity),
      );
      expect(after.height, table.grid.headerHeight + 4 * table.grid.rowHeight);
    });

    test('the choice moves with the rows of the model', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      table.grid.selectionModel.select(2);
      expect(table.grid.selectedItem?.name, 'beta');

      table.model.removeAt(0);

      expect(table.grid.selectedItem?.name, 'beta');
    });

    test('the chosen row is painted with the color of the choice', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      _clickRow(table.grid, window, 1);

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final rects = renderer.commands.whereType<DrawRectCommand>().toList();

      expect(
        rects.any(
          (command) => command.paint.color == table.grid.resolvedSelectionColor,
        ),
        isTrue,
      );
    });

    test('the ring of the focus stands around the chosen row', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      _clickRow(table.grid, window, 2);

      final ring = table.grid.focusRingBounds;
      final row = table.grid.rowRect(2);
      expect(ring.left, closeTo(row.left, 0.01));
      expect(ring.top, closeTo(row.top, 0.01));
      expect(ring.width, closeTo(row.width, 0.01));
    });

    test('the ring of the focus is cut by the body of the table', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      _clickRow(table.grid, window, 0);

      // The rows scroll, so the chosen row leaves the body of the table.
      table.grid.scrollTo(vertical: 80);
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      // The ring of the focus is drawn while the body of the table is cut
      // out, so it never stands outside of the table.
      final color = table.grid.resolvedFocusRingColor;
      final body = table.grid.bodyArea;
      final clips = <Rect>[];
      var inside = 0;
      var outside = 0;
      for (final command in renderer.commands) {
        if (command is PushClipRectCommand) {
          clips.add(command.rect);
        } else if (command is PopClipCommand) {
          if (clips.isNotEmpty) clips.removeLast();
        } else if (command is DrawRectCommand && command.paint.color == color) {
          if (clips.contains(body)) {
            inside++;
          } else {
            outside++;
          }
        }
      }

      expect(inside, greaterThan(0));
      expect(outside, 0);
    });

    test('the table is a list of the tree of the semantics', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      final node = window.semanticsTree.nodeFor(table.grid);
      expect(node, isNotNull);
      expect(node!.role, SemanticsRole.list);
      expect(node.value, '0 of 3');
    });

    test('the theme of Blueprint paints the table', () {
      final grid = DataGrid<_Row>(columns: _columns());
      final window = Window(content: grid);
      window.theme = blueprintLightTheme;

      expect(grid.labelColor.normal, const Color(0xFF1C2127));
      expect(grid.headerLabelColor.normal, const Color(0xFF1C2127));
      expect(grid.sortIndicatorColor, const Color(0xFF2D72D2));
      expect(grid.rowHeight, 28);
      expect(grid.headerHeight, 32);
    });

    test('the theme of Aqua paints the table', () {
      final grid = DataGrid<_Row>(columns: _columns());
      final window = Window(content: grid);
      window.theme = aquaLightTheme;

      expect(grid.labelColor.normal, const Color(0xFF000000));
      expect(grid.sortIndicatorColor, const Color(0xFF3B7DD8));
    });
  });

  group('The scroll of the table', () {
    test('the table has no scroll bar when the rows fit', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      expect(table.grid.isVerticalScrollBarVisible, isFalse);
      expect(table.grid.canScrollVertically, isFalse);
      expect(table.grid.maxVerticalOffset, 0);
    });

    test('the table shows the scroll bar when the rows do not fit', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      expect(table.grid.isVerticalScrollBarVisible, isTrue);
      expect(table.grid.canScrollVertically, isTrue);
      expect(table.grid.contentHeight, 20 * table.grid.rowHeight);
      expect(table.grid.viewportHeight, lessThan(table.grid.contentHeight));
      expect(table.grid.maxVerticalOffset, greaterThan(0));
    });

    test('the wheel scrolls the rows', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      window.dispatchMouseWheel(const Point(100, 100), deltaY: -1);

      expect(table.grid.verticalOffset, DataGrid.wheelScrollDistance);
      expect(table.grid.verticalScrollBar.value, table.grid.verticalOffset);
    });

    test('the scroll of the rows is limited by the last row', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      table.grid.scrollTo(vertical: 100000);

      expect(table.grid.verticalOffset, table.grid.maxVerticalOffset);
    });

    test('the scroll up at the top of the table does nothing', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      table.grid.scrollBy(vertical: -100);

      expect(table.grid.verticalOffset, 0);
    });

    test('the wheel up at the top of the table does nothing', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      window.dispatchMouseWheel(const Point(100, 100), deltaY: 1);

      expect(table.grid.verticalOffset, 0);
    });

    test('the wheel scrolls the rows by a part of a line', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      // The wheel of a real device gives a part of a line.
      window.dispatchMouseWheel(const Point(100, 100), deltaY: -0.5916667);

      expect(table.grid.verticalOffset, closeTo(28.4, 0.01));
    });

    test('the scroll bar moves the rows', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      table.grid.verticalScrollBar.value = 120;

      expect(table.grid.verticalOffset, 120);
    });

    test('the rows scroll under the strip of the headers', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      final header = table.grid.headerArea;
      final first = table.grid.rowRect(0);
      table.grid.scrollTo(vertical: 100);

      expect(table.grid.headerArea, header);
      expect(table.grid.rowRect(0).top, lessThan(first.top));
      expect(table.grid.rowRect(0).bottom, lessThanOrEqualTo(header.bottom));
    });

    test('the rows keep their order while the table scrolls', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      table.grid.sortColumnIndex = 0;
      table.grid.sortDirection = DataGridSortDirection.ascending;
      final order = table.grid.items.map((row) => row.name).toList();

      table.grid.scrollTo(vertical: 120);

      expect(table.grid.items.map((row) => row.name).toList(), order);
      expect(table.grid.verticalOffset, 120);
    });

    test('the chosen row stays in the visible part of the table', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      table.grid.selectionModel.select(15);

      expect(table.grid.selectedRow, 15);
      expect(table.grid.verticalOffset, greaterThan(0));
      final rect = table.grid.rowRect(15);
      expect(rect.top, greaterThanOrEqualTo(table.grid.bodyArea.top));
      expect(rect.bottom, lessThanOrEqualTo(table.grid.bodyArea.bottom));
    });

    test('the choice stays with its row while the table scrolls', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      table.grid.selectionModel.select(3);
      expect(table.grid.selectedItem?.name, 'row-3');

      table.grid.scrollTo(vertical: 200);

      expect(table.grid.selectedItem?.name, 'row-3');
      expect(table.grid.selectedRow, 3);
    });

    test('the choice stays with its row when the table is sorted', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      table.grid.selectionModel.select(3);
      expect(table.grid.selectedItem?.name, 'row-3');

      table.grid.sortColumnIndex = 1;
      table.grid.sortDirection = DataGridSortDirection.ascending;

      expect(table.grid.selectedItem?.name, 'row-3');
    });

    test(
      'the page up and the page down keys move the choice by a page',
      () async {
        final table = _tableOf(20);
        final window = Window(width: 400, height: 200, content: table.grid);
        await window.show();
        window.updateLayout();
        table.grid.focus();

        window.dispatchKeyDown('down');
        expect(table.grid.selectedRow, 0);

        window.dispatchKeyDown('pagedown');
        expect(table.grid.selectedRow, 5);

        window.dispatchKeyDown('pagedown');
        expect(table.grid.selectedRow, 10);
        expect(table.grid.verticalOffset, greaterThan(0));
        // The chosen row stays in the visible part of the table.
        final rect = table.grid.rowRect(10);
        expect(rect.top, greaterThanOrEqualTo(table.grid.bodyArea.top));
        expect(rect.bottom, lessThanOrEqualTo(table.grid.bodyArea.bottom));

        window.dispatchKeyDown('pageup');
        expect(table.grid.selectedRow, 5);
      },
    );

    test(
      'the table has no horizontal scroll bar when the columns fit',
      () async {
        final table = _table();
        final window = Window(width: 400, height: 200, content: table.grid);
        await window.show();
        window.updateLayout();

        expect(table.grid.isHorizontalScrollBarVisible, isFalse);
        expect(table.grid.canScrollHorizontally, isFalse);
        expect(table.grid.maxHorizontalOffset, 0);
      },
    );

    test(
      'the table shows the horizontal scroll bar when the columns do not fit',
      () async {
        final table = _wideTableOf(20);
        final window = Window(width: 400, height: 200, content: table.grid);
        await window.show();
        window.updateLayout();

        expect(table.grid.isHorizontalScrollBarVisible, isTrue);
        expect(table.grid.canScrollHorizontally, isTrue);
        expect(table.grid.contentWidth, 580);
        expect(table.grid.viewportWidth, lessThan(table.grid.contentWidth));
        expect(table.grid.maxHorizontalOffset, greaterThan(0));
      },
    );

    test('the wheel scrolls the columns', () async {
      final table = _wideTableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      window.dispatchMouseWheel(const Point(100, 100), deltaX: 1);

      expect(table.grid.horizontalOffset, DataGrid.wheelScrollDistance);
      expect(table.grid.horizontalScrollBar.value, table.grid.horizontalOffset);
    });

    test('the scroll of the columns is limited by the last column', () async {
      final table = _wideTableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      table.grid.scrollTo(horizontal: 100000);

      expect(table.grid.horizontalOffset, table.grid.maxHorizontalOffset);
    });

    test('the scroll of the columns to the left does nothing', () async {
      final table = _wideTableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      table.grid.scrollBy(horizontal: -100);

      expect(table.grid.horizontalOffset, 0);
    });

    test('the horizontal scroll bar moves the columns', () async {
      final table = _wideTableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      table.grid.horizontalScrollBar.value = 100;

      expect(table.grid.horizontalOffset, 100);
    });

    test('the columns move with their titles and their cells', () async {
      final table = _wideTableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      final header = table.grid.headerRect(1);
      final cell = table.grid.cellRect(1, 0);

      table.grid.scrollTo(horizontal: 60);

      expect(table.grid.headerRect(1).left, header.left - 60);
      expect(table.grid.cellRect(1, 0).left, cell.left - 60);
    });

    test('the choice stays with its row while the columns scroll', () async {
      final table = _wideTableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      table.grid.selectionModel.select(3);
      expect(table.grid.selectedItem?.name, 'row-3');

      table.grid.scrollTo(horizontal: 100);

      expect(table.grid.selectedItem?.name, 'row-3');
      expect(table.grid.verticalOffset, 0);
    });

    test('the bars of the table do not stand on one another', () async {
      final table = _wideTableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      final vertical = table.grid.verticalScrollBar.bounds;
      final horizontal = table.grid.horizontalScrollBar.bounds;

      expect(horizontal.right, lessThanOrEqualTo(vertical.left));
      expect(vertical.bottom, lessThanOrEqualTo(horizontal.top));
    });
  });

  group('The widgets of the cells', () {
    test('the cell shows the widget of its own', () async {
      final table = _tableWithWidgetsOf(3);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final texts = _textsOf(renderer);

      expect(texts, contains('size ${table.grid.items.first.size}'));
      // The text of the value of the column is not drawn, because the cell
      // holds a widget.
      expect(texts, isNot(contains('${table.grid.items.first.size}')));
    });

    test(
      'the table builds the widgets only for the rows that it shows',
      () async {
        final table = _tableWithWidgetsOf(20);
        final window = Window(width: 400, height: 200, content: table.grid);
        await window.show();
        window.updateLayout();
        window.renderFrame(RecordingDrawingContext());

        final widgets = table.grid.logicalChildren.whereType<Label>().toList();

        expect(widgets, isNotEmpty);
        expect(widgets.length, lessThan(20));
      },
    );

    test('the widget of a cell takes the data of its row', () async {
      final table = _tableWithWidgetsOf(3);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();
      window.renderFrame(RecordingDrawingContext());

      final widgets = table.grid.logicalChildren.whereType<Label>().toList();
      final row = widgets.first.dataContext as _Row?;

      expect(row, isNotNull);
      expect(widgets.first.text, 'size ${row!.size}');
    });

    test(
      'the widgets of the cells are released when the row goes away',
      () async {
        final table = _tableWithWidgetsOf(20);
        final window = Window(width: 400, height: 200, content: table.grid);
        await window.show();
        window.updateLayout();
        window.renderFrame(RecordingDrawingContext());

        final before = table.grid.logicalChildren.whereType<Label>().toList();

        table.grid.scrollTo(vertical: 400);
        window.renderFrame(RecordingDrawingContext());

        final after = table.grid.logicalChildren.whereType<Label>().toList();
        final released = before.where((widget) => !after.contains(widget));

        expect(released, isNotEmpty);
        expect(released.every((widget) => widget.isDisposed), isTrue);
      },
    );

    test(
      'the widgets of the cells are built anew when the table is sorted',
      () async {
        final table = _tableWithWidgetsOf(3);
        final window = Window(width: 400, height: 200, content: table.grid);
        await window.show();
        window.updateLayout();
        window.renderFrame(RecordingDrawingContext());

        final before = table.grid.logicalChildren.whereType<Label>().toList();

        table.grid.sortColumnIndex = 0;
        table.grid.sortDirection = DataGridSortDirection.ascending;
        window.renderFrame(RecordingDrawingContext());

        final after = table.grid.logicalChildren.whereType<Label>().toList();

        expect(after, isNotEmpty);
        expect(before.every((widget) => widget.isDisposed), isTrue);
        expect(after.first.text, 'size ${table.grid.items.first.size}');
      },
    );
  });

  group('The context menu of the table', () {
    test('the secondary button opens the menu of the row', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      var built = 0;
      table.grid.contextMenuBuilder = (grid, item, row) {
        built++;
        return Menu(items: [MenuItem(text: 'Open ${item.name}')]);
      };

      final rect = table.grid.rowRect(1);
      window.dispatchPointerDown(
        Point(rect.left + 10, rect.top + 4),
        button: PointerButton.secondary,
      );

      expect(built, 1);
      expect(table.grid.isContextMenuOpen, isTrue);
      // The row under the pointer is chosen.
      expect(table.grid.selectedRow, 1);
    });

    test('the table without a builder ignores the secondary button', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      final rect = table.grid.rowRect(1);
      window.dispatchPointerDown(
        Point(rect.left + 10, rect.top + 4),
        button: PointerButton.secondary,
      );

      expect(table.grid.isContextMenuOpen, isFalse);
      expect(table.grid.selectedRow, -1);
    });

    test('the menu of the row holds the items of the builder', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      Menu? menu;
      table.grid.contextMenuBuilder = (grid, item, row) {
        menu = Menu(
          items: [
            MenuItem(text: 'Open'),
            MenuItem(text: 'Rename ${item.name}'),
          ],
        );
        return menu;
      };

      final rect = table.grid.rowRect(0);
      window.dispatchPointerDown(
        Point(rect.left + 10, rect.top + 4),
        button: PointerButton.secondary,
      );

      expect(menu, isNotNull);
      expect(menu!.items.length, 2);
      expect(menu!.items[1].text, 'Rename gamma');
    });

    test('the menu of the table closes when it is told to close', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      table.grid.contextMenuBuilder = (grid, item, row) =>
          Menu(items: [MenuItem(text: 'Open')]);

      final rect = table.grid.rowRect(0);
      window.dispatchPointerDown(
        Point(rect.left + 10, rect.top + 4),
        button: PointerButton.secondary,
      );

      expect(table.grid.isContextMenuOpen, isTrue);

      table.grid.closeContextMenu();

      expect(table.grid.isContextMenuOpen, isFalse);
    });
  });

  group('The choice of the rows', () {
    test('the table chooses many rows at once', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();
      table.grid.focus();

      window.dispatchKeyDown('down');
      expect(table.grid.selectedRows, [0]);

      window.dispatchKeyDown('down', shiftPressed: true);

      expect(table.grid.selectedRows, [0, 1]);
      expect(table.grid.selectedRow, 1);
    });

    test('the control with A chooses every row', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();
      table.grid.focus();

      window.dispatchKeyDown('a', controlPressed: true);

      expect(table.grid.selectedRows.length, 20);
    });

    test('a click chooses one row and drops the others', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      _clickRow(table.grid, window, 1);
      expect(table.grid.selectedRows, [1]);

      _clickRow(table.grid, window, 3);

      expect(table.grid.selectedRows, [3]);
      expect(table.grid.selectedRow, 3);
    });

    test('every second row takes the color of the stripes', () async {
      final table = _tableOf(20);
      table.grid.alternatingRowColor = const Color(0x11000000);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final stripes = renderer.commands
          .whereType<DrawRectCommand>()
          .where((command) => command.paint.color.value == 0x11000000)
          .toList();

      expect(stripes, isNotEmpty);
      // The stripes stand on the odd rows, the first row stays plain.
      expect(stripes.first.rect.top, table.grid.rowRect(1).top);
    });

    test('the rows have no stripes by default', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final stripes = renderer.commands.whereType<DrawRectCommand>().where(
        (command) => command.paint.color.value == 0x11000000,
      );

      expect(stripes, isEmpty);
    });

    test('the control with a click adds the row to the choice', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      _clickRow(table.grid, window, 1);
      expect(table.grid.selectedRows, [1]);

      _clickRowWith(table.grid, window, 3, controlPressed: true);

      expect(table.grid.selectedRows, [1, 3]);
    });

    test(
      'the control with a click takes the row away from the choice',
      () async {
        final table = _tableOf(20);
        final window = Window(width: 400, height: 200, content: table.grid);
        await window.show();
        window.updateLayout();

        _clickRow(table.grid, window, 1);
        _clickRowWith(table.grid, window, 3, controlPressed: true);
        _clickRowWith(table.grid, window, 3, controlPressed: true);

        expect(table.grid.selectedRows, [1]);
      },
    );

    test('the shift with a click extends the choice', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      _clickRow(table.grid, window, 1);
      _clickRowWith(table.grid, window, 4, shiftPressed: true);

      expect(table.grid.selectedRows, [1, 2, 3, 4]);
      expect(table.grid.selectedRow, 4);
    });

    test('the shift with a click extends the choice from the anchor', () async {
      final table = _tableOf(20);
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      _clickRow(table.grid, window, 5);
      _clickRowWith(table.grid, window, 2, shiftPressed: true);

      expect(table.grid.selectedRows, [2, 3, 4, 5]);
    });
  });

  group('The width of the columns', () {
    test(
      'the border between the columns changes the width of the column',
      () async {
        final table = _table();
        final window = Window(width: 400, height: 200, content: table.grid);
        await window.show();
        window.updateLayout();

        final header = table.grid.headerRect(0);
        final border = Point(header.right, header.top + 4);
        window.dispatchPointerDown(border);
        window.dispatchPointerMove(Point(border.x + 40, border.y));
        window.dispatchPointerUp(Point(border.x + 40, border.y));

        expect(table.grid.columnWidth(0), 120 + 40);
        expect(table.grid.columnWidth(1), 80);
      },
    );

    test('the width of a column can be set by the program', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      expect(table.grid.setColumnWidth(0, 200), isTrue);
      expect(table.grid.columnWidth(0), 200);
      expect(table.grid.contentWidth, 200 + 80);

      // The width is not less than the smallest one.
      table.grid.setColumnWidth(0, 1);
      expect(table.grid.columnWidth(0), DataGrid.minimumColumnWidth);
    });

    test(
      'the table has no borders when the columns cannot be resized',
      () async {
        final table = _table();
        table.grid.canResizeColumns = false;
        final window = Window(width: 400, height: 200, content: table.grid);
        await window.show();
        window.updateLayout();

        final header = table.grid.headerRect(0);
        final border = Point(header.right, header.top + 4);
        window.dispatchPointerDown(border);
        window.dispatchPointerMove(Point(border.x + 40, border.y));
        window.dispatchPointerUp(Point(border.x + 40, border.y));

        expect(table.grid.columnWidth(0), 120);
      },
    );

    test('the border of a column stands at the edge of the column', () async {
      final table = _table();
      final window = Window(width: 400, height: 200, content: table.grid);
      await window.show();
      window.updateLayout();

      final header = table.grid.headerRect(0);
      final border = Point(header.right, header.top + 4);
      window.dispatchPointerMove(border);

      expect(window.cursor, Cursor.resizeHorizontal);
    });
  });
}
