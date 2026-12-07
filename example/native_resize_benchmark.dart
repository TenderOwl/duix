import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// Measures the cost of a live resize of the window.
///
/// The benchmark resizes the window of the system step by step and measures the
/// time between the resize and the frame that shows the new size. The resize
/// comes as an event of the system, so the measurement holds the whole path:
/// the event, the layout of the page, the drawing of the window and the
/// picture on the screen. The flag --no-cache turns the cache of the drawings
/// off.
Future<void> main(List<String> args) async {
  const steps = 30;
  const stepWidth = 12.0;
  const stepHeight = 8.0;
  final withCache = !args.contains('--no-cache');
  final host = await SdlSkiaHost.initialize(diagnosticsEnabled: true);

  final children = <UIElement>[];
  for (var row = 0; row < 40; row++) {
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
    title: 'DUI — resize benchmark',
    width: 960,
    height: 640,
    content: scroller,
  );
  window.theme = blueprintLightTheme;
  window.cacheEnabled = withCache;

  try {
    await host.showWindow(window);
    window.updateLayout();

    // The first frames warm the cache of the drawings and the text.
    for (var warm = 0; warm < 5; warm++) {
      _paintFrame(host, window);
    }

    final latencies = <int>[];
    var paints = 0;
    var width = window.logicalSize.width;
    var height = window.logicalSize.height;
    for (var step = 0; step < steps; step++) {
      // The window grows and shrinks, so the size of the window changes on
      // every step and the page is laid out again.
      final grow = step.isEven;
      width = grow ? width + stepWidth : width - stepWidth;
      height = grow ? height + stepHeight : height - stepHeight;

      final watch = Stopwatch()..start();
      final paintsBefore = window.paintPassCount;
      host.resizeWindow(window, width, height);
      _paintResize(host, window, width, height, paintsBefore);
      latencies.add(watch.elapsedMicroseconds);
      paints += window.paintPassCount - paintsBefore;
    }

    latencies.sort();
    final total = latencies.fold<int>(0, (sum, value) => sum + value);
    print(
      'Native resize benchmark '
      '(cache ${withCache ? 'on' : 'off'}):',
    );
    print('  steps: $steps, step: $stepWidth x $stepHeight px');
    print(
      '  latency avg=${_microseconds(total / latencies.length)}, '
      'median=${_microseconds(latencies[latencies.length ~/ 2].toDouble())}, '
      'max=${_microseconds(latencies.last.toDouble())}',
    );
    // The number of the frames per step tells whether the window is painted
    // once or twice on a resize.
    print(
      '  frames per step: '
      '${(paints / steps).toStringAsFixed(2)}',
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

/// Waits for the frame that shows the new size of the window.
///
/// The resize of the window of the system comes as an event of the system, so
/// the frame is painted when the events are served. The size of the window of
/// the system is rounded to its pixels, so the size of the content is compared
/// with a tolerance of a pixel.
void _paintResize(
  SdlSkiaHost host,
  Window window,
  double width,
  double height,
  int paintsBefore,
) {
  for (var round = 0; round < 200; round++) {
    final size = window.logicalSize;
    if (window.paintPassCount > paintsBefore &&
        (size.width - width).abs() <= 1 &&
        (size.height - height).abs() <= 1) {
      return;
    }
    host.waitForEvent(window);
    host.presentWindow(window);
  }
  throw StateError('The window did not take the new size.');
}

String _microseconds(double value) => '${value.toStringAsFixed(1)} us';
