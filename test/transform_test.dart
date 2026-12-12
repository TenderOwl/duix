import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('Transform', () {
    test('the shift moves a point', () {
      const transform = Transform(offsetX: 10, offsetY: -5);

      expect(transform.map(const Point(1, 2)), const Point(11, -3));
    });

    test('the scale grows a point about the origin', () {
      const transform = Transform(scaleX: 2, scaleY: 3);

      expect(transform.map(const Point(2, 4)), const Point(4, 12));
    });

    test('the turn moves a point around the origin', () {
      final transform = Transform(rotation: Transform.halfTurn);

      final point = transform.map(const Point(10, 0));
      expect(point.x, closeTo(-10, 0.0001));
      expect(point.y, closeTo(0, 0.0001));
    });

    test('the scale happens around the origin that is given', () {
      const transform = Transform(scaleX: 2, scaleY: 2);

      expect(
        transform.map(const Point(10, 10), origin: const Point(10, 10)),
        const Point(10, 10),
      );
      expect(
        transform.map(const Point(20, 20), origin: const Point(10, 10)),
        const Point(30, 30),
      );
    });

    test('the opposite of the matrix takes a point back', () {
      final transform = Transform(
        offsetX: 4,
        offsetY: 8,
        scaleX: 2,
        scaleY: 2,
        rotation: 0.5,
      );
      const point = Point(30, 40);
      const origin = Point(10, 10);

      final mapped = transform.map(point, origin: origin);
      final back = transform.unmap(mapped, origin: origin);

      expect(back.x, closeTo(point.x, 0.0001));
      expect(back.y, closeTo(point.y, 0.0001));
    });

    test('the identity transform changes nothing', () {
      const transform = Transform.identity;

      expect(transform.isIdentity, isTrue);
      expect(transform.map(const Point(7, 9)), const Point(7, 9));
    });
  });

  group('The context of the drawing', () {
    test('the context remembers the change of the drawing', () {
      final context = RecordingDrawingContext();

      context.pushTransform(const Transform(offsetX: 10));
      context.drawRect(
        const Rect.fromLTWH(0, 0, 10, 10),
        const Paint(Color(0xFF000000)),
      );
      context.popTransform();

      final commands = context.commands;
      expect(commands.whereType<PushTransformCommand>(), hasLength(1));
      expect(commands.whereType<PopTransformCommand>(), hasLength(1));
      final rect = commands.whereType<DrawRectCommand>().first.rect;
      expect(rect, const Rect.fromLTWH(10, 0, 10, 10));
    });

    test('the change of the drawing stands on the change above it', () {
      final context = RecordingDrawingContext();

      context.pushTransform(const Transform(offsetX: 10));
      context.pushTransform(const Transform(offsetX: 5));
      context.drawRect(
        const Rect.fromLTWH(0, 0, 10, 10),
        const Paint(Color(0xFF000000)),
      );
      context.popTransform();
      context.popTransform();

      final rect = context.commands.whereType<DrawRectCommand>().first.rect;
      expect(rect.left, 15);
    });
  });

  group('The transform of an element', () {
    test('the drawing of the element goes through the transform', () async {
      final child = _FixedElement(const Size(200, 100));
      final window = Window(width: 200, height: 100, content: child);
      await window.show();
      window.updateLayout();

      // The element stands at (0, 0) and is 200 wide and 100 high, so the
      // change happens around its middle at (100, 50).
      child.renderTransform = const Transform(scaleX: 2, scaleY: 2);
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final rect = renderer.commands.whereType<DrawRectCommand>().first.rect;
      expect(rect.width, closeTo(400, 0.01));
      expect(rect.height, closeTo(200, 0.01));
      expect(rect.left, closeTo(-100, 0.01));
      expect(rect.top, closeTo(-50, 0.01));
    });

    test('the place of the element in the layout does not change', () async {
      final child = _FixedElement(const Size(200, 100));
      final window = Window(width: 200, height: 100, content: child);
      await window.show();
      window.updateLayout();

      child.renderTransform = const Transform(scaleX: 2, scaleY: 2);
      window.updateLayout();

      expect(child.bounds, const Rect.fromLTWH(0, 0, 200, 100));
    });

    test('the pointer takes the transform back', () async {
      final child = _FixedElement(const Size(200, 100));
      final window = Window(width: 200, height: 100, content: child);
      await window.show();
      window.updateLayout();

      child.renderTransform = const Transform(scaleX: 2, scaleY: 2);
      window.updateLayout();

      // The element is drawn twice as big, so the pointer reaches it further
      // away than the place where it stands.
      expect(child.hitTest(const Point(250, 50)), same(child));
      expect(child.hitTest(const Point(350, 50)), isNull);
    });

    test('the element sees the place in its own space', () async {
      final child = _FixedElement(const Size(200, 100));
      final window = Window(width: 200, height: 100, content: child);
      await window.show();
      window.updateLayout();

      child.renderTransform = const Transform(scaleX: 2, scaleY: 2);
      window.updateLayout();

      expect(child.localPositionOf(const Point(250, 50)), const Point(175, 50));
    });
  });
}

final class _FixedElement extends UIElement {
  _FixedElement(this.size);

  final Size size;

  @override
  Size measureCore(Size availableSize) => size;

  @override
  void renderCore(DrawingContext context) {
    context.drawRect(bounds, const Paint(Color(0xFF000000)));
  }
}
