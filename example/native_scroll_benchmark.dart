import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// Measures the cost of a frame while the page of the theme scrolls.
///
/// The benchmark scrolls a page of the theme of Blueprint and measures the
/// time between the scroll and the frame that shows it. The flag --no-cache
/// turns the cache of the drawings off, so the two runs can be compared.
Future<void> main(List<String> args) async {
  const steps = 60;
  const stepPixels = 24.0;
  final withCache = !args.contains('--no-cache');
  // The theme of Aqua paints its controls with gradients, and the gradient runs
  // in the coordinates of the window, so the cache keeps the place of such a
  // shape in its key. The flag --aqua measures that theme.
  final aqua = args.contains('--aqua');
  final rows = _rows(args);
  final host = await SdlSkiaHost.initialize(diagnosticsEnabled: true);

  final children = <UIElement>[];
  for (var row = 0; row < rows; row++) {
    children.add(Label(text: 'Row $row', fontSize: 18));
    children.add(
      Button(content: Label(text: 'Button $row'))
        ..addCssClass('intent-primary'),
    );
  }

  final scroller = ScrollViewer(
    content: StackPanel(
      spacing: 12,
      padding: const EdgeInsets.all(24),
      children: children,
    ),
  );
  final window = Window(
    title: 'DUI — scroll benchmark',
    width: 960,
    height: 640,
    content: scroller,
  );
  window.theme = aqua ? aquaLightTheme : blueprintLightTheme;
  window.cacheEnabled = withCache;

  try {
    await host.showWindow(window);
    window.updateLayout();

    // The first frames warm the cache of the drawings and the text.
    for (var warm = 0; warm < 5; warm++) {
      _paintFrame(host, window);
    }

    final latencies = <int>[];
    var offset = 0.0;
    for (var step = 0; step < steps; step++) {
      final watch = Stopwatch()..start();
      scroller.scrollTo(horizontal: 0, vertical: offset);
      offset += stepPixels;
      _paintFrame(host, window);
      latencies.add(watch.elapsedMicroseconds);
    }

    latencies.sort();
    final total = latencies.fold<int>(0, (sum, value) => sum + value);
    print(
      'Native scroll benchmark '
      '(theme ${aqua ? 'Aqua' : 'Blueprint'}, cache '
      '${withCache ? 'on' : 'off'}):',
    );
    print('  steps: $steps, step: $stepPixels px, rows: $rows');
    print(
      '  latency avg=${_microseconds(total / latencies.length)}, '
      'median=${_microseconds(latencies[latencies.length ~/ 2].toDouble())}, '
      'max=${_microseconds(latencies.last.toDouble())}',
    );

    // The whole window is painted again, as a resize of the window does.
    final repaints = <int>[];
    for (var step = 0; step < steps ~/ 4; step++) {
      final watch = Stopwatch()..start();
      window.addFullDamage();
      window.requestFrame();
      _paintFrame(host, window);
      repaints.add(watch.elapsedMicroseconds);
    }
    repaints.sort();
    final repaintTotal = repaints.fold<int>(0, (sum, value) => sum + value);
    print(
      '  whole window: avg=${_microseconds(repaintTotal / repaints.length)}, '
      'median=${_microseconds(repaints[repaints.length ~/ 2].toDouble())}, '
      'max=${_microseconds(repaints.last.toDouble())}',
    );
    print('  diagnostics: ${host.diagnosticsFor(window)}');
  } finally {
    host.dispose();
  }
}

/// Paints the frame that waits for the window.
void _paintFrame(SdlSkiaHost host, Window window) {
  while (window.frameScheduled) {
    host.waitForEvent(window);
    host.presentWindow(window);
  }
}

/// The number of the rows of the page of the benchmark.
int _rows(List<String> args) {
  for (var index = 0; index < args.length - 1; index++) {
    if (args[index] != '--rows') continue;
    final value = int.tryParse(args[index + 1]);
    if (value != null && value > 0) return value;
  }
  return 40;
}

String _microseconds(double value) => '${value.toStringAsFixed(1)} us';
