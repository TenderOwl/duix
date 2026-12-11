@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/dui.dart';
import 'package:duix/src/native/native_bindings.dart';
import 'package:duix/src/native/sdl_skia_host.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The color of the ring of the focus of the test.
const _ring = 0xffff00ff;

/// A row of the table of the test.
class _Row {
  const _Row(this.name);

  final String name;
}

/// How many pixels of the ring of the focus stand outside of the table.
int _ringOutsideOfTheTable(
  NativeBindings bindings,
  Pointer<DuiWindowOpaque> window,
  Rect table,
) {
  final metrics = using((arena) => bindings.windowMetrics(window, arena));
  final width = metrics.physicalWidth;
  final height = metrics.physicalHeight;
  final scale = metrics.displayScale;
  final buffer = calloc<Uint32>(width * height);
  try {
    expect(
      bindings.windowReadPixels(window, 0, 0, width, height, buffer),
      1,
      reason: bindings.lastError,
    );
    var outside = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (buffer[y * width + x] != _ring) continue;
        final left = x / scale;
        final top = y / scale;
        if (left >= table.left &&
            left < table.right &&
            top >= table.top &&
            top < table.bottom) {
          continue;
        }
        outside++;
      }
    }
    return outside;
  } finally {
    calloc.free(buffer);
  }
}

/// How many pixels of the ring of the focus stand in the table.
int _ringInsideOfTheTable(
  NativeBindings bindings,
  Pointer<DuiWindowOpaque> window,
  Rect table,
) {
  final metrics = using((arena) => bindings.windowMetrics(window, arena));
  final width = metrics.physicalWidth;
  final height = metrics.physicalHeight;
  final scale = metrics.displayScale;
  final buffer = calloc<Uint32>(width * height);
  try {
    bindings.windowReadPixels(window, 0, 0, width, height, buffer);
    var inside = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (buffer[y * width + x] != _ring) continue;
        final left = x / scale;
        final top = y / scale;
        if (left >= table.left &&
            left < table.right &&
            top >= table.top &&
            top < table.bottom) {
          inside++;
        }
      }
    }
    return inside;
  } finally {
    calloc.free(buffer);
  }
}

void main() {
  test('the ring of the focus does not stand outside of the table', () async {
    final host = await SdlSkiaHost.initialize();
    final grid = DataGrid<_Row>(
      model: ListModel<_Row>([
        for (var index = 0; index < 12; index++) _Row('row $index'),
      ]),
      columns: [
        DataGridColumn<_Row>(
          title: 'Name',
          value: (row) => row.name,
          width: 220,
        ),
      ],
    );
    grid.maxHeight = 280;

    // The label under the table shows that the table does not paint over it.
    final window = Window(
      width: 640,
      height: 400,
      content: StackPanel(
        spacing: 12,
        padding: const EdgeInsets.all(24),
        children: [
          grid,
          Label(text: 'under the table'),
        ],
      ),
    );
    window.theme = blueprintLightTheme;
    // The ring of the focus has a color of its own, so the pixels of it can
    // be told from the pixels of the theme.
    grid.focusRingColor = StateValue.constant(const Color(_ring));

    try {
      await host.showWindow(window);
      window.updateLayout();

      final bindings = NativeBindings.open();
      final handle = host.nativeHandle(window);

      // A click on a row chooses it, and the table takes the focus.
      final row = grid.rowRect(0);
      final onRow = Point(row.left + 10, row.top + 4);
      window.dispatchPointerDown(onRow);
      window.dispatchPointerUp(onRow);
      window.updateLayout();
      window.addFullDamage();
      host.presentWindow(window);

      // The ring of the focus stands around the chosen row.
      expect(
        _ringInsideOfTheTable(bindings, handle, grid.bounds),
        greaterThan(0),
      );
      expect(_ringOutsideOfTheTable(bindings, handle, grid.bounds), 0);

      // The rows scroll, so the chosen row leaves the body of the table. The
      // ring is cut by the body, so it does not stand over the strip of the
      // headers and not outside of the table.
      grid.scrollTo(vertical: 40);
      window.updateLayout();
      window.addFullDamage();
      host.presentWindow(window);

      expect(_ringOutsideOfTheTable(bindings, handle, grid.bounds), 0);
    } finally {
      host.dispose();
    }
  });
}
