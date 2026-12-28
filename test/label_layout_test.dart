import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test('headless text layout provides deterministic editing geometry', () {
    const factory = HeadlessTextLayoutFactory();
    final layout = factory.create(
      const TextLayoutOptions(
        text: 'ab\ncd',
        fontSize: 10,
        maxWidth: 200,
        scale: 1,
      ),
    );

    expect(layout.width, 12);
    expect(layout.height, 26);
    expect(layout.baseline, 10);
    expect(layout.hitTest(const Point(6, 13)), const TextPosition(4));
    final caret = layout.caretRect(4);
    expect(
      (caret.left, caret.top, caret.width, caret.height),
      (6.0, 13.0, 0.0, 13.0),
    );
    final selection = layout.selectionRects(1, 4);
    expect(selection, hasLength(2));
    expect(
      selection
          .map((rect) => (rect.left, rect.top, rect.width, rect.height))
          .toList(),
      [(6.0, 0.0, 6.0, 13.0), (0.0, 13.0, 6.0, 13.0)],
    );

    layout.dispose();
    layout.dispose();
    expect(layout.isDisposed, isTrue);
    expect(() => layout.width, throwsStateError);
    expect(() => layout.hitTest(const Point(0, 0)), throwsStateError);
  });

  test('Label reuses layout and invalidates every cache input', () async {
    final factory = _CountingTextLayoutFactory();
    final text = Label(text: 'first');
    final window = Window(
      width: 200,
      height: 100,
      textLayoutFactory: factory,
      content: text,
    );
    await window.show();
    final renderer = RecordingDrawingContext();

    window.renderFrame(renderer);
    expect(factory.created, hasLength(1));
    final initial = factory.created.single;

    window.renderFrame(renderer);
    expect(factory.created, hasLength(1));
    expect(initial.isDisposed, isFalse);

    text.color = const StateValue.constant(Color(0xFF123456));
    window.renderFrame(renderer);
    expect(factory.created, hasLength(1), reason: 'Color is paint-only.');

    text.text = 'changed';
    window.renderFrame(renderer);
    expect(factory.created, hasLength(2));
    expect(initial.isDisposed, isTrue);

    text.fontSize = 18;
    window.renderFrame(renderer);
    expect(factory.created, hasLength(3));

    text.alignment = TextAlignment.center;
    window.renderFrame(renderer);
    expect(factory.created, hasLength(4));

    window.updateDevicePixelRatio(2);
    window.renderFrame(renderer);
    expect(factory.created, hasLength(5));

    window.resize(120, 100);
    window.renderFrame(renderer);
    expect(factory.created, hasLength(6));

    final last = factory.created.last;
    window.close();
    expect(last.isDisposed, isTrue);
  });

  test('Label measurement respects available width', () {
    final text = Label(text: 'aaaa', fontSize: 10);

    final size = text.measure(const Size(12, 100));

    expect(size.width, 12);
    // The text does not fit into the width, so it is wrapped into two lines.
    expect(size.height, 26);
  });

  test(
    'a label without a room does not ask the backend for a layout',
    () async {
      final factory = _CountingTextLayoutFactory();
      final text = Label(text: 'aaaa', fontSize: 10);
      final window = Window(
        width: 200,
        height: 100,
        textLayoutFactory: factory,
        content: text,
      );
      await window.show();
      final before = factory.created.length;

      // The label is measured without a room for its text. The backend cannot
      // build a layout without a width, so the label asks for nothing.
      final size = text.measure(const Size(0, 100));

      expect(size.width, 0);
      expect(size.height, 0);
      expect(
        factory.created,
        hasLength(before),
        reason: 'The backend is not asked for a layout without a width.',
      );
    },
  );

  test('the label hands the family of the font to the backend', () async {
    final factory = _RecordingTextLayoutFactory();
    final text = Label(text: 'first', fontFamily: 'Consolas');
    final window = Window(
      width: 200,
      height: 100,
      textLayoutFactory: factory,
      content: text,
    );
    await window.show();
    final renderer = RecordingDrawingContext();

    window.renderFrame(renderer);
    expect(factory.options, isNotEmpty);
    expect(factory.options.last.fontFamily, 'Consolas');

    text.fontFamily = 'Menlo';
    window.renderFrame(renderer);

    expect(factory.options.last.fontFamily, 'Menlo');
  });

  test('the text of a label never leaves the label', () async {
    final text = Label(text: 'aaaa', fontSize: 10);
    final box = _FixedBox(text, const Size(12, 13));
    final window = Window(width: 200, height: 100, content: box);
    await window.show();
    window.updateLayout();
    final renderer = RecordingDrawingContext();

    window.renderFrame(renderer);

    // The text does not fit in the label, so it takes two lines, and the
    // second one stands under the label. The text is cut by the edge of the
    // label, so it never runs over the content around it.
    final lines = renderer.commands.whereType<DrawTextCommand>();
    expect(lines.length, 2);
    final clip = renderer.commands
        .whereType<PushClipRectCommand>()
        .map((command) => command.rect)
        .firstWhere((rect) => rect == text.bounds);
    expect(clip, text.bounds);
    expect(clip.height, 13);
  });
}

/// A control that holds its child in a box of its own.
final class _FixedBox extends Control {
  _FixedBox(this.child, this.size);

  final UIElement child;
  final Size size;

  @override
  Iterable<UIElement> get logicalChildren => [child];

  @override
  Size measureCore(Size availableSize) => size;

  @override
  void arrangeCore(Rect finalRect) {
    child.arrange(
      Rect.fromLTWH(finalRect.left, finalRect.top, size.width, size.height),
    );
  }

  @override
  void renderCore(DrawingContext context) {
    child.render(context);
  }
}

final class _RecordingTextLayoutFactory implements TextLayoutFactory {
  static const _headless = HeadlessTextLayoutFactory();

  final options = <TextLayoutOptions>[];

  @override
  TextLayout create(TextLayoutOptions options) {
    this.options.add(options);
    return _headless.create(options);
  }
}

final class _CountingTextLayoutFactory implements TextLayoutFactory {
  static const _headless = HeadlessTextLayoutFactory();

  final created = <TextLayout>[];

  @override
  TextLayout create(TextLayoutOptions options) {
    final layout = _headless.create(options);
    created.add(layout);
    return layout;
  }
}
