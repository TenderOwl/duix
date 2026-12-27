import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('scroll bar', () {
    test('the thumb shows the part of the range that is visible', () async {
      final bar = ScrollBar(minimum: 0, maximum: 50, viewportSize: 50);
      final window = Window(width: 200, height: 100, content: bar);
      await window.show();
      window.updateLayout();

      expect(bar.isScrollable, isTrue);
      expect(bar.trackLength, 100);
      expect(bar.extent, 100);
      expect(bar.thumbRect.height, closeTo(50, 0.001));
      expect(bar.thumbRect.top, closeTo(0, 0.001));

      bar.value = 25;
      expect(bar.thumbRect.top, closeTo(25, 0.001));

      bar.value = 50;
      expect(bar.thumbRect.top, closeTo(50, 0.001));
    });

    test('a bar without a range has no thumb', () async {
      final bar = ScrollBar();
      final window = Window(width: 200, height: 100, content: bar);
      await window.show();
      window.updateLayout();

      expect(bar.isScrollable, isFalse);
      expect(bar.thumbRect, Rect.zero);
    });

    test(
      'the thumb can be dragged and the value follows the pointer',
      () async {
        final bar = ScrollBar(minimum: 0, maximum: 50, viewportSize: 50);
        final window = Window(width: 200, height: 100, content: bar);
        await window.show();
        window.updateLayout();
        final thumb = bar.thumbRect;
        final start = Point(thumb.left + 5, thumb.top + 10);

        window.dispatchPointerDown(start);
        expect(window.hasPointerCapture(bar), isTrue);
        window.dispatchPointerMove(Point(start.x, start.y + 25));
        expect(bar.value, closeTo(25, 0.001));
        window.dispatchPointerMove(Point(start.x, start.y + 1000));
        expect(bar.value, 50);
        window.dispatchPointerMove(Point(start.x, start.y - 1000));
        expect(bar.value, 0);
        window.dispatchPointerUp(const Point(0, 0));
        expect(window.hasPointerCapture(bar), isFalse);
      },
    );

    test('a click on the track scrolls by one page', () async {
      final bar = ScrollBar(minimum: 0, maximum: 50, viewportSize: 50);
      final window = Window(width: 200, height: 100, content: bar);
      await window.show();
      window.updateLayout();

      window.dispatchPointerDown(const Point(100, 80));
      expect(bar.value, 50);

      bar.value = 25;
      window.dispatchPointerDown(const Point(100, 10));
      expect(bar.value, 0);
    });

    test('a click on the track does not take the pointer', () async {
      final bar = ScrollBar(minimum: 0, maximum: 50, viewportSize: 50);
      final window = Window(width: 200, height: 100, content: bar);
      await window.show();
      window.updateLayout();

      // The click on the track belongs to the bar itself, so the bar scrolls
      // by a page and does not drag the thumb.
      window.dispatchPointerDown(const Point(100, 80));

      expect(window.hasPointerCapture(bar), isFalse);
    });

    test('the value stays inside the range', () async {
      final bar = ScrollBar(minimum: 10, maximum: 50, viewportSize: 50);
      final window = Window(width: 200, height: 100, content: bar);
      await window.show();
      window.updateLayout();

      bar.value = -100;
      expect(bar.value, 10);
      bar.value = 100;
      expect(bar.value, 50);
    });

    test('the bar draws the track and the thumb', () async {
      final bar = ScrollBar(minimum: 0, maximum: 50, viewportSize: 50);
      final window = Window(width: 200, height: 100, content: bar);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final rectangles = renderer.commands
          .whereType<DrawRectCommand>()
          .toList();
      expect(rectangles.length, 2);
      expect(rectangles.first.paint.color.value, 0xFFF0F0F0);
      expect(rectangles.last.paint.color.value, 0xFFA0A0A0);
      expect(rectangles.last.rect, bar.thumbRect);
    });

    test('a horizontal bar measures the other way', () async {
      final bar =
          ScrollBar(
              orientation: Orientation.horizontal,
              minimum: 0,
              maximum: 50,
              viewportSize: 50,
            )
            ..horizontalAlignment = HorizontalAlignment.left
            ..verticalAlignment = VerticalAlignment.top;
      final window = Window(width: 200, height: 100, content: bar);
      await window.show();
      window.updateLayout();

      expect(bar.trackLength, 200);
      expect(bar.thumbRect.width, closeTo(100, 0.001));
      expect(bar.thumbRect.height, closeTo(8, 0.001));
    });

    test('the thumb takes the width that the theme names', () async {
      final bar = ScrollBar(minimum: 0, maximum: 50, viewportSize: 50)
        ..thumbThickness = StateValue.constant(6);
      final window = Window(width: 200, height: 100, content: bar);
      await window.show();
      window.updateLayout();

      // The thumb stands in the middle of the bar, so it keeps the room of the
      // bar on both sides of it.
      expect(bar.thumbRect.width, closeTo(6, 0.001));
      expect(bar.thumbRect.left, closeTo((bar.bounds.width - 6) / 2, 0.001));
    });

    test('the thumb grows under the pointer', () async {
      final bar = ScrollBar(minimum: 0, maximum: 50, viewportSize: 50)
        ..thumbThickness = const StateValue<double>(normal: 6, hovered: 8);
      final window = Window(width: 200, height: 100, content: bar);
      await window.show();
      window.updateLayout();

      expect(bar.thumbRect.width, closeTo(6, 0.001));

      window.dispatchPointerMove(const Point(100, 50));

      expect(bar.isPointerOver, isTrue);
      expect(bar.thumbRect.width, closeTo(8, 0.001));
    });

    test('a big radius makes the thumb a capsule', () async {
      final bar = ScrollBar(minimum: 0, maximum: 50, viewportSize: 50)
        ..thumbThickness = StateValue.constant(6)
        ..thumbRadius = 999;
      final window = Window(width: 200, height: 100, content: bar);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final thumb = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .toList();
      expect(thumb, isNotEmpty);
      // The radius never exceeds the half of the width of the thumb, so the
      // thumb is a capsule.
      expect(thumb.first.radiusX, closeTo(3, 0.001));
      expect(thumb.first.radiusY, closeTo(3, 0.001));
    });
  });

  group('the arrows of a scroll bar', () {
    test('the arrows of a vertical bar stand at the lower end', () async {
      final bar = ScrollBar(minimum: 0, maximum: 50, viewportSize: 50)
        ..showsArrows = true;
      final window = Window(width: 200, height: 100, content: bar);
      await window.show();
      window.updateLayout();

      expect(bar.arrowArea, Rect.fromLTWH(0, 70, 200, 30));
      expect(bar.backArrowRect, Rect.fromLTWH(0, 70, 200, 15));
      expect(bar.forwardArrowRect, Rect.fromLTWH(0, 85, 200, 15));
      // The thumb travels between the start of the bar and the arrows.
      expect(bar.scrollTrackLength, 70);
      expect(bar.thumbRect.bottom, lessThanOrEqualTo(70));
    });

    test('the arrows of a horizontal bar stand at the right end', () async {
      final bar =
          ScrollBar(
              orientation: Orientation.horizontal,
              minimum: 0,
              maximum: 50,
              viewportSize: 50,
            )
            ..showsArrows = true
            ..horizontalAlignment = HorizontalAlignment.left
            ..verticalAlignment = VerticalAlignment.top;
      final window = Window(width: 200, height: 100, content: bar);
      await window.show();
      window.updateLayout();

      expect(bar.arrowArea, Rect.fromLTWH(170, 0, 30, 12));
      expect(bar.backArrowRect, Rect.fromLTWH(170, 0, 15, 12));
      expect(bar.forwardArrowRect, Rect.fromLTWH(185, 0, 15, 12));
      expect(bar.scrollTrackLength, 170);
    });

    test('a click on an arrow scrolls the bar by one line', () async {
      final bar = ScrollBar(minimum: 0, maximum: 50, viewportSize: 50)
        ..showsArrows = true
        ..lineStep = 10;
      final window = Window(width: 200, height: 100, content: bar);
      await window.show();
      window.updateLayout();

      window.dispatchPointerDown(const Point(100, 90));
      expect(bar.value, 10);
      window.dispatchPointerUp(const Point(100, 90));

      window.dispatchPointerDown(const Point(100, 75));
      expect(bar.value, 0);
      window.dispatchPointerUp(const Point(100, 75));
    });

    test('the bar draws the arrows', () async {
      final bar = ScrollBar(minimum: 0, maximum: 50, viewportSize: 50)
        ..showsArrows = true;
      final window = Window(width: 200, height: 100, content: bar);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final arrows = renderer.commands.whereType<DrawPathCommand>().toList();
      expect(arrows, hasLength(2));
      expect(arrows.first.paint.color.value, 0xFF5A5A5A);
    });

    test('a bar without the arrows draws no arrow', () async {
      final bar = ScrollBar(minimum: 0, maximum: 50, viewportSize: 50);
      final window = Window(width: 200, height: 100, content: bar);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      expect(renderer.commands.whereType<DrawPathCommand>(), isEmpty);
    });
  });
}
