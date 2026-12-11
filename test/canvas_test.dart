import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test('the children stand at their own points', () {
    final first = _FixedElement(const Size(20, 10));
    final second = _FixedElement(const Size(30, 15));
    final canvas = Canvas(children: [first, second]);

    Canvas.put(first, left: 10, top: 20);
    Canvas.put(second, left: 100, top: 50);
    _layout(canvas);

    expect(first.bounds, const Rect.fromLTWH(10, 20, 20, 10));
    expect(second.bounds, const Rect.fromLTWH(100, 50, 30, 15));
  });

  test('the canvas measures the box of its children', () {
    final first = _FixedElement(const Size(20, 10));
    final second = _FixedElement(const Size(30, 15));
    final canvas = Canvas(children: [first, second]);

    Canvas.put(first, left: 10, top: 20);
    Canvas.put(second, left: 100, top: 50);
    _layout(canvas);

    expect(canvas.desiredSize, const Size(130, 65));
  });

  test('the width and the height give the child its size', () {
    final child = _FixedElement(const Size(20, 10));
    final canvas = Canvas(children: [child]);

    Canvas.put(child, left: 10, top: 20);
    Canvas.setWidth(child, 80);
    Canvas.setHeight(child, 40);
    _layout(canvas);

    expect(child.bounds, const Rect.fromLTWH(10, 20, 80, 40));
    expect(canvas.desiredSize, const Size(90, 60));
  });

  test('the alignment of the child decides where it stands in its place', () {
    final child = _FixedElement(const Size(20, 10));
    final canvas = Canvas(children: [child]);

    Canvas.setWidth(child, 100);
    Canvas.setHeight(child, 40);
    child.horizontalAlignment = HorizontalAlignment.center;
    child.verticalAlignment = VerticalAlignment.center;
    _layout(canvas);

    expect(child.bounds, const Rect.fromLTWH(40, 15, 20, 10));
  });

  test('the points and the sizes are read back', () {
    final child = _FixedElement(const Size(20, 10));

    expect(Canvas.getLeft(child), 0);
    expect(Canvas.getTop(child), 0);
    expect(Canvas.getWidth(child), double.infinity);
    expect(Canvas.getHeight(child), double.infinity);

    Canvas.setLeft(child, 25);
    Canvas.setTop(child, 35);
    Canvas.setWidth(child, 45);
    Canvas.setHeight(child, 55);

    expect(Canvas.getLeft(child), 25);
    expect(Canvas.getTop(child), 35);
    expect(Canvas.getWidth(child), 45);
    expect(Canvas.getHeight(child), 55);
  });

  test('the hidden child does not take part in the box', () {
    final visible = _FixedElement(const Size(20, 10));
    final hidden = _FixedElement(const Size(30, 15))..isVisible = false;
    final canvas = Canvas(children: [visible, hidden]);

    Canvas.put(visible, left: 10, top: 20);
    Canvas.put(hidden, left: 100, top: 50);
    _layout(canvas);

    expect(canvas.desiredSize, const Size(30, 30));
  });

  test('the canvas rejects an invalid point and an invalid size', () {
    final child = _FixedElement(const Size(20, 10));

    expect(() => Canvas.setLeft(child, double.infinity), throwsArgumentError);
    expect(() => Canvas.setTop(child, double.nan), throwsArgumentError);
    expect(() => Canvas.setWidth(child, -1), throwsArgumentError);
    expect(() => Canvas.setWidth(child, double.nan), throwsArgumentError);
    expect(() => Canvas.setHeight(child, -1), throwsArgumentError);

    expect(Canvas.getLeft(child), 0);
    expect(Canvas.getTop(child), 0);
  });

  test('the canvas does not lay its children out', () {
    final child = _FixedElement(const Size(20, 10));
    final canvas = Canvas(children: [child]);

    Canvas.put(child, left: 10, top: 20);
    _layout(canvas, const Size(300, 200));

    // The place of the child does not follow the size of the canvas.
    expect(child.bounds, const Rect.fromLTWH(10, 20, 20, 10));
  });

  test('the canvas cuts the children that stand outside of it', () {
    final child = _PaintedElement(const Color(0xFFFF0000));
    final canvas = Canvas(children: [child]);

    // The child stands half outside of the canvas.
    Canvas.setLeft(child, 90);
    Canvas.setTop(child, 90);
    _layout(canvas, const Size(100, 100));

    final renderer = RecordingDrawingContext();
    canvas.render(renderer);

    // The child is drawn while the canvas cuts the picture, so it never
    // stands outside of the canvas.
    final clips = <Rect>[];
    var inside = 0;
    var outside = 0;
    for (final command in renderer.commands) {
      if (command is PushClipRectCommand) {
        clips.add(command.rect);
      } else if (command is PopClipCommand) {
        if (clips.isNotEmpty) clips.removeLast();
      } else if (command is DrawRectCommand &&
          command.paint.color == const Color(0xFFFF0000)) {
        if (clips.contains(canvas.bounds)) {
          inside++;
        } else {
          outside++;
        }
      }
    }

    expect(inside, greaterThan(0));
    expect(outside, 0);
  });
}

void _layout(Canvas canvas, [Size available = const Size(200, 100)]) {
  canvas.measure(available);
  canvas.arrange(Rect.fromLTWH(0, 0, available.width, available.height));
}

final class _FixedElement extends UIElement {
  _FixedElement(this.size);

  final Size size;

  @override
  Size measureCore(Size availableSize) => size;
}

final class _PaintedElement extends UIElement {
  _PaintedElement(this.color);

  final Color color;

  @override
  Size measureCore(Size availableSize) => const Size(20, 20);

  @override
  void renderCore(DrawingContext context) {
    context.drawRect(bounds, Paint(color));
  }
}
