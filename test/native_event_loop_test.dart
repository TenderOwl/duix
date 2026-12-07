@Tags(['native'])
library;

import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';
import 'package:test/test.dart';

void main() {
  late SdlSkiaHost host;

  setUpAll(() async {
    host = await SdlSkiaHost.initialize();
  });

  tearDownAll(() {
    host.dispose();
  });

  test('the event loop ends with the window', () async {
    final window = Window(
      width: 320,
      height: 200,
      content: Label(text: 'Event loop'),
    );
    var timerFired = false;

    final loop = host.runWindow(window);
    Timer(const Duration(milliseconds: 50), () {
      timerFired = true;
      host.closeWindow(window);
    });

    await loop;

    expect(
      timerFired,
      isTrue,
      reason: 'the loop has to give the Dart event loop a chance to run',
    );
    expect(host.isOpen(window), isFalse);
  });

  test('the event loop paints the frames of the window', () async {
    final label = Label(text: 'Frames');
    final window = Window(width: 320, height: 200, content: label);

    final loop = host.runWindow(window);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await host.closeWindow(window);
    await loop;

    expect(label.desiredSize.width, greaterThan(0));
    expect(window.paintPassCount, greaterThan(0));
  });

  test('a waiting frame does not stop the events of the system', () {
    const timeout = Duration(milliseconds: 16);

    expect(
      eventWaitTime(frameScheduled: true, timeout: timeout),
      Duration.zero,
      reason: 'the queue of the system has to be pumped even then',
    );
    expect(
      eventWaitTime(frameScheduled: false, timeout: timeout),
      timeout,
      reason: 'an idle window waits for the events',
    );
  });

  test('the window keeps painting while the default button pulses', () async {
    final button = Button(content: Label(text: 'OK'), isDefault: true);
    final window = Window(width: 320, height: 200, content: button);

    final loop = host.runWindow(window);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final painted = window.paintPassCount;
    // The pulse stops with the window, so its phase is read before the close.
    final phase = button.pulsePhase;
    await host.closeWindow(window);
    await loop;

    expect(
      phase,
      greaterThan(0),
      reason: 'the default button of the window pulses',
    );
    expect(
      painted,
      greaterThan(0),
      reason: 'the window paints every frame of the pulse',
    );
  });

  test('the window paints once on a resize', () async {
    final window = Window(
      width: 320,
      height: 200,
      content: Label(text: 'Size'),
    );
    final loop = host.runWindow(window);
    await Future<void>.delayed(const Duration(milliseconds: 200));

    final painted = window.paintPassCount;
    host.resizeWindow(window, 400, 260);
    // The window of the system answers with the new size as an event, so the
    // window takes the new size when the events are served.
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while ((window.logicalSize.width - 400).abs() > 1 &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(
      (window.logicalSize.width - 400).abs(),
      lessThanOrEqualTo(1),
      reason: 'the window took the new size',
    );
    // The system sends the new size twice: the size of the window and the
    // size of its pixels. The window paints once, not twice.
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final passes = window.paintPassCount - painted;
    await host.closeWindow(window);
    await loop;

    expect(
      passes,
      equals(1),
      reason: 'the window paints the frame of the new size once',
    );
  });

  test('the window paints the region that changed', () async {
    final button = Button(content: Label(text: 'OK'), isDefault: true);
    final label = Label(text: 'Aqua');
    final window = Window(
      width: 320,
      height: 200,
      content: StackPanel(children: [button, label]),
    );

    final loop = host.runWindow(window);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final painted = window.paintPassCount;
    // The change of the label asks for a frame that paints only the region of
    // the label, the rest of the window keeps its pixels.
    label.invalidatePaint();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await host.closeWindow(window);
    await loop;

    expect(
      window.paintPassCount,
      greaterThan(painted),
      reason: 'the window paints the frame of the change',
    );
  });
}
