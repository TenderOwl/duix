import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test(
    'scheduler coalesces invalidations and separates layout from paint',
    () async {
      final text = Label(text: 'Initial');
      final window = Window(width: 200, height: 100, content: text);
      var wakeUps = 0;
      window.setFrameRequestHandler(() => wakeUps++);
      await window.show();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);
      expect(
        (
          window.scheduledFrameCount,
          window.layoutPassCount,
          window.paintPassCount,
          wakeUps,
        ),
        (1, 1, 1, 1),
      );

      text.text = 'First';
      text.text = 'Second';
      text.color = const StateValue.constant(Color(0xFF123456));
      window.requestFrame();
      expect(window.frameScheduled, isTrue);
      expect(window.scheduledFrameCount, 2);
      expect(wakeUps, 2);

      window.renderFrame(renderer);
      expect(
        (
          window.scheduledFrameCount,
          window.layoutPassCount,
          window.paintPassCount,
        ),
        (2, 2, 2),
      );
      expect(text.text, 'Second');
      expect(window.frameScheduled, isFalse);

      renderer.commands.clear();
      window.renderFrame(renderer);
      expect(renderer.commands, isEmpty);
      expect(window.layoutPassCount, 2);
      expect(window.paintPassCount, 2);
    },
  );

  test('invalidate during paint preserves the next scheduled frame', () async {
    final text = Label(text: 'Initial');
    final window = Window(content: text);
    await window.show();
    window.renderFrame(RecordingDrawingContext());

    var invalidateDuringPaint = true;
    final paint = _PaintCallbackElement(() {
      if (!invalidateDuringPaint) return;
      invalidateDuringPaint = false;
      window.requestFrame();
    });
    window.content = paint;
    window.renderFrame(RecordingDrawingContext());

    expect(window.frameScheduled, isTrue);
    expect(window.scheduledFrameCount, 3);
    window.renderFrame(RecordingDrawingContext());
    expect(window.frameScheduled, isFalse);
  });

  test('a change that the frame takes needs no frame of its own', () async {
    final scroller = ScrollViewer(
      content: StackPanel(
        children: [for (var row = 0; row < 20; row++) Label(text: 'Row $row')],
      ),
    );
    final window = Window(width: 200, height: 100, content: scroller);
    await window.show();
    final renderer = RecordingDrawingContext();

    window.renderFrame(renderer);
    expect(window.paintPassCount, 1);

    // The size of the window changes, so the scroll bars of the viewer follow
    // the new size of the viewport. The change happens while the frame is
    // laid out, and the frame paints the whole window, so the frame takes the
    // change and no other frame is needed.
    window.resize(300, 150);
    window.takePaintDamage();
    window.renderFrame(renderer);

    expect(window.paintPassCount, 2);
    expect(window.frameScheduled, isFalse);
  });

  test(
    'a change that the frame does not take needs a frame of its own',
    () async {
      final host = _FakeHost(
        paintPending: true,
        region: Rect.fromLTWH(100, 100, 10, 10),
      );
      final element = _PlainElement()..mountTo(host);

      // The region of the frame stands far from the element, so the frame does
      // not paint the element and the change needs a frame of its own.
      element.invalidatePaint();

      expect(host.frames, 1);
    },
  );

  test('a change outside of a frame needs a frame of its own', () async {
    final host = _FakeHost(paintPending: false);
    final element = _PlainElement()..mountTo(host);

    element.invalidatePaint();

    expect(host.frames, 1);
  });

  test('recursive layout is rejected and the scheduler recovers', () async {
    late Window window;
    final element = _RecursiveLayoutElement(() => window.updateLayout());
    window = Window(content: element);
    await window.show();

    expect(
      () => window.renderFrame(RecordingDrawingContext()),
      throwsStateError,
    );
    expect(window.layoutPassCount, 0);

    window.content = Label(text: 'Recovered');
    window.renderFrame(RecordingDrawingContext());
    expect(window.layoutPassCount, 1);
    expect(window.paintPassCount, 1);
  });
}

final class _PaintCallbackElement extends UIElement {
  _PaintCallbackElement(this.onPaint);

  final void Function() onPaint;

  @override
  Size measureCore(Size availableSize) => Size.zero;

  @override
  void renderCore(DrawingContext context) => onPaint();
}

/// A host that answers the questions of an element about the frame.
final class _FakeHost implements WindowHost {
  _FakeHost({required this.paintPending, this.region});

  /// Whether the paint of the frame that is being built is still ahead.
  final bool paintPending;

  /// The region of the frame that is being built.
  final Rect? region;

  /// The number of the frames that the host was asked for.
  int frames = 0;

  @override
  bool get isFramePaintPending => paintPending;

  @override
  Rect? get frameDamage => region;

  @override
  void addPaintDamage(UIElement element) {}

  @override
  void requestFrame() => frames++;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// An element that draws nothing.
final class _PlainElement extends UIElement {
  @override
  Size measureCore(Size availableSize) => Size.zero;
}

final class _RecursiveLayoutElement extends UIElement {
  _RecursiveLayoutElement(this.onMeasure);

  final void Function() onMeasure;

  @override
  Size measureCore(Size availableSize) {
    onMeasure();
    return Size.zero;
  }
}
