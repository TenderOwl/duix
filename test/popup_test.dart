import 'dart:math' as math;

import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('popup layer', () {
    test('a popup is placed below the area that opened it', () async {
      final window = Window(
        width: 200,
        height: 200,
        content: Label(text: 'Base'),
      );
      await window.show();

      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );
      window.updateLayout();

      expect(window.overlay.isOpen, isTrue);
      expect(window.overlay.popupRect, const Rect.fromLTWH(10, 30, 40, 20));
    });

    test('a popup follows the placement', () async {
      final window = Window(
        width: 200,
        height: 200,
        content: Label(text: 'Base'),
      );
      await window.show();
      const owner = Rect.fromLTWH(10, 40, 50, 20);

      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: owner,
        placement: PopupPlacement.above,
      );
      window.updateLayout();
      expect(window.overlay.popupRect, const Rect.fromLTWH(10, 20, 40, 20));

      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: owner,
        placement: PopupPlacement.right,
      );
      window.updateLayout();
      expect(window.overlay.popupRect, const Rect.fromLTWH(60, 40, 40, 20));

      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: owner,
        placement: PopupPlacement.left,
      );
      window.updateLayout();
      expect(window.overlay.popupRect, const Rect.fromLTWH(-30, 40, 40, 20));

      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: owner,
        pointerPosition: const Point(80, 90),
        placement: PopupPlacement.atPointer,
      );
      window.updateLayout();
      expect(window.overlay.popupRect, const Rect.fromLTWH(80, 90, 40, 20));
    });

    test('a popup that does not fit below opens above', () async {
      final window = Window(
        width: 200,
        height: 200,
        content: Label(text: 'Base'),
      );
      await window.show();

      window.overlay.open(
        _FixedControl(const Size(40, 60)),
        ownerArea: const Rect.fromLTWH(10, 160, 50, 20),
      );
      window.updateLayout();

      expect(window.overlay.popupRect.top, 100);
    });

    test('the popup is drawn above the content of the window', () async {
      final window = Window(
        width: 200,
        height: 200,
        content: _FixedControl(const Size(200, 200)),
      );
      await window.show();
      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final rectangles = renderer.commands
          .whereType<DrawRectCommand>()
          .toList();
      expect(rectangles.length, 2);
      expect(rectangles.first.rect, const Rect.fromLTWH(0, 0, 200, 200));
      expect(rectangles.last.rect, const Rect.fromLTWH(10, 30, 40, 20));
    });

    test(
      'a click outside of the popup closes it and does not reach the content',
      () async {
        var clicks = 0;
        final content = _FixedControl(
          const Size(200, 200),
          onPointerDown: () => clicks++,
        );
        final window = Window(width: 200, height: 200, content: content);
        await window.show();
        window.overlay.open(
          _FixedControl(const Size(40, 20)),
          ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
        );
        window.updateLayout();

        window.dispatchPointerDown(const Point(150, 150));

        expect(window.overlay.isOpen, isFalse);
        expect(clicks, 0);
      },
    );

    test('a click inside of the popup reaches the popup', () async {
      var clicks = 0;
      final window = Window(
        width: 200,
        height: 200,
        content: _FixedControl(const Size(200, 200)),
      );
      await window.show();
      window.overlay.open(
        _FixedControl(const Size(40, 20), onPointerDown: () => clicks++),
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );
      window.updateLayout();

      window.dispatchPointerDown(const Point(20, 35));

      expect(clicks, 1);
      expect(window.overlay.isOpen, isTrue);
    });

    test('escape closes the popup and the focus goes back', () async {
      final content = Button(content: Label(text: 'Base'));
      final window = Window(width: 200, height: 200, content: content);
      await window.show();
      content.focus();
      expect(window.focusedElement, same(content));
      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );

      expect(window.focusedElement, same(window.overlay));

      window.dispatchKeyDown('escape');

      expect(window.overlay.isOpen, isFalse);
      expect(window.focusedElement, same(content));
    });

    test('a closed popup does not take the clicks of the window', () async {
      var clicks = 0;
      final window = Window(
        width: 200,
        height: 200,
        content: _FixedControl(
          const Size(200, 200),
          onPointerDown: () => clicks++,
        ),
      );
      await window.show();

      window.dispatchPointerDown(const Point(150, 150));

      expect(clicks, 1);
    });
  });

  group('the animation of a popup', () {
    test('the popup fades in when it opens', () async {
      final window = Window(
        width: 200,
        height: 200,
        content: Label(text: 'Base'),
      );
      await window.show();
      window.overlay.animationDuration = const Duration(milliseconds: 120);
      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );

      // The popup stands at once, but it is not seen yet.
      expect(window.overlay.isOpen, isTrue);
      expect(window.overlay.animationProgress, 0);

      await Future<void>.delayed(const Duration(milliseconds: 60));
      final middle = window.overlay.animationProgress;
      expect(middle, greaterThan(0));
      expect(middle, lessThan(1));

      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(window.overlay.animationProgress, 1);
    });

    test('the popup is closed at once and goes away at its end', () async {
      final window = Window(
        width: 200,
        height: 200,
        content: Label(text: 'Base'),
      );
      await window.show();
      window.overlay.animationDuration = const Duration(milliseconds: 120);
      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));

      window.overlay.close();

      // The popup is closed at once, but its content stays in the layer while
      // the animation runs.
      expect(window.overlay.isOpen, isFalse);
      expect(window.overlay.content, isNotNull);
      expect(window.overlay.animationProgress, greaterThan(0));

      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(window.overlay.content, isNull);
      expect(window.overlay.animationProgress, 0);
    });

    test('the popup is drawn with the transparency of the animation', () async {
      final window = Window(
        width: 200,
        height: 200,
        content: Label(text: 'Base'),
      );
      await window.show();
      window.overlay.animationDuration = const Duration(milliseconds: 120);
      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      // The drawing of the popup stands under the transparency of the
      // animation.
      final opacity = renderer.commands
          .whereType<PushOpacityCommand>()
          .toList();
      expect(opacity.length, 1);
      expect(opacity.first.opacity, greaterThan(0));
      expect(opacity.first.opacity, lessThan(1));
      final rectangles = renderer.commands
          .whereType<DrawRectCommand>()
          .toList();
      expect(rectangles.last.paint.opacity, greaterThan(0));
      expect(rectangles.last.paint.opacity, lessThan(1));
    });

    test('a popup without an animation stands at once', () async {
      final window = Window(
        width: 200,
        height: 200,
        content: Label(text: 'Base'),
      );
      await window.show();
      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );

      expect(window.overlay.animationProgress, 1);
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(renderer.commands.whereType<PushOpacityCommand>(), isEmpty);
    });

    test('a popup that goes takes no clicks', () async {
      var popupClicks = 0;
      var contentClicks = 0;
      final window = Window(
        width: 200,
        height: 200,
        content: _FixedControl(
          const Size(200, 200),
          onPointerDown: () => contentClicks++,
        ),
      );
      await window.show();
      window.overlay.animationDuration = const Duration(milliseconds: 120);
      window.overlay.open(
        _FixedControl(const Size(40, 20), onPointerDown: () => popupClicks++),
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));

      window.overlay.close();
      // The popup stands on the screen while it goes, so it takes the clicks
      // and the content under it does not react to them.
      window.dispatchPointerDown(const Point(20, 35));

      expect(popupClicks, 0);
      expect(contentClicks, 0);
    });

    test('a popup that comes back while it goes stands at once', () async {
      final window = Window(
        width: 200,
        height: 200,
        content: Label(text: 'Base'),
      );
      await window.show();
      window.overlay.animationDuration = const Duration(milliseconds: 120);
      final content = _FixedControl(const Size(40, 20));
      window.overlay.open(
        content,
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));

      window.overlay.close();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      window.overlay.open(
        content,
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );

      expect(window.overlay.isOpen, isTrue);
      expect(window.overlay.content, same(content));
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(window.overlay.content, same(content));
      expect(window.overlay.animationProgress, 1);
    });
  });

  group('the scale of a popup', () {
    test(
      'the popup grows from the size of the animation to its full size',
      () async {
        final window = Window(
          width: 200,
          height: 200,
          content: Label(text: 'Base'),
        );
        await window.show();
        window.overlay.animationDuration = const Duration(milliseconds: 120);
        window.overlay.animationScale = 0.5;

        window.overlay.open(
          _FixedControl(const Size(40, 20)),
          ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
        );

        // The popup stands at once, but it is not at its full size yet.
        expect(window.overlay.scale, 0.5);

        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(window.overlay.scale, 1);
      },
    );

    test('the drawing of the popup is smaller while it comes', () async {
      final window = Window(
        width: 200,
        height: 200,
        content: Label(text: 'Base'),
      );
      await window.show();
      window.overlay.animationDuration = const Duration(milliseconds: 120);
      window.overlay.animationScale = 0.5;

      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final rectangle = renderer.commands.whereType<DrawRectCommand>().last;

      // The popup takes the place of the owner and it grows from the middle of
      // the edge of the owner, so it is half as big while it comes.
      expect(rectangle.rect.width, 20);
      expect(rectangle.rect.height, 10);
      expect(rectangle.rect.left, 22.5);
      expect(rectangle.rect.top, 30);
    });

    test('the arrow of the popup grows with it', () async {
      final window = Window(
        width: 200,
        height: 200,
        content: Label(text: 'Base'),
      );
      await window.show();
      window.overlay.animationDuration = const Duration(milliseconds: 120);
      window.overlay.animationScale = 0.5;
      window.overlay.arrowSize = 8;

      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );
      window.updateLayout();

      final small = window.overlay.arrowPoints;
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final full = window.overlay.arrowPoints;

      expect(small.length, 3);
      expect(full.length, 3);
      // The base of the arrow is twice as wide as the arrow itself.
      expect((full[1].x - full[2].x).abs(), 16);
      expect((small[1].x - small[2].x).abs(), 8);
    });

    test('the pointer follows the popup that grows', () async {
      var clicks = 0;
      final window = Window(
        width: 200,
        height: 200,
        content: Label(text: 'Base'),
      );
      await window.show();
      window.overlay.animationDuration = const Duration(milliseconds: 120);
      window.overlay.animationScale = 0.5;

      window.overlay.open(
        _FixedControl(const Size(40, 20), onPointerDown: () => clicks++),
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );
      window.updateLayout();

      // The popup is seen at half of its size, so the click reaches it.
      window.dispatchPointerDown(const Point(25, 35));
      expect(clicks, 1);
      expect(window.overlay.isOpen, isTrue);

      // The place the popup takes in the layout is empty now, and a click
      // there closes the popup.
      window.dispatchPointerDown(const Point(12, 35));
      expect(window.overlay.isOpen, isFalse);
    });

    test(
      'a popup that comes back while it goes does not shrink twice',
      () async {
        final window = Window(
          width: 200,
          height: 200,
          content: Label(text: 'Base'),
        );
        await window.show();
        window.overlay.animationDuration = const Duration(milliseconds: 120);
        window.overlay.animationScale = 0.5;
        final content = _FixedControl(const Size(40, 20));

        window.overlay.open(
          content,
          ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
        );
        await Future<void>.delayed(const Duration(milliseconds: 200));

        window.overlay.close();
        await Future<void>.delayed(const Duration(milliseconds: 30));
        window.overlay.open(
          content,
          ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
        );

        // The size of the animation is in the drawing of the content once and
        // not twice.
        expect(
          content.renderTransform!.scaleX,
          closeTo(window.overlay.scale, 0.0001),
        );

        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(window.overlay.animationProgress, 1);
        expect(window.overlay.scale, 1);
        // The content keeps the change of the drawing of the program.
        expect(content.renderTransform, isNull);
      },
    );

    test('a popup without a scale stands at its full size', () async {
      final window = Window(
        width: 200,
        height: 200,
        content: Label(text: 'Base'),
      );
      await window.show();

      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );
      window.updateLayout();

      expect(window.overlay.scale, 1);
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      final rectangle = renderer.commands.whereType<DrawRectCommand>().last;
      expect(rectangle.rect, const Rect.fromLTWH(10, 30, 40, 20));
    });
  });

  group('the arrow of a popup', () {
    test('the arrow points at the owner of the popup', () async {
      final window = Window(
        width: 200,
        height: 200,
        content: Label(text: 'Base'),
      );
      await window.show();
      window.overlay.arrowSize = 8;
      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );
      window.updateLayout();

      // The popup stands below its owner, so the arrow points up and its tip
      // stands at the lower edge of the owner.
      expect(window.overlay.popupRect, const Rect.fromLTWH(10, 38, 40, 20));
      expect(window.overlay.arrowPoints.length, 3);
      expect(window.overlay.arrowPoints.first, const Point(30, 30));
    });

    test('the arrow follows the placement of the popup', () async {
      final window = Window(
        width: 200,
        height: 200,
        content: Label(text: 'Base'),
      );
      await window.show();
      window.overlay.arrowSize = 8;
      const owner = Rect.fromLTWH(10, 40, 50, 20);

      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: owner,
        placement: PopupPlacement.above,
      );
      window.updateLayout();
      expect(window.overlay.arrowPoints.first, const Point(30, 40));

      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: owner,
        placement: PopupPlacement.right,
      );
      window.updateLayout();
      expect(window.overlay.arrowPoints.first, const Point(60, 50));

      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: owner,
        placement: PopupPlacement.left,
      );
      window.updateLayout();
      expect(window.overlay.arrowPoints.first, const Point(10, 50));
    });

    test('a popup at the pointer has no arrow', () async {
      final window = Window(
        width: 200,
        height: 200,
        content: Label(text: 'Base'),
      );
      await window.show();
      window.overlay.arrowSize = 8;
      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
        pointerPosition: const Point(80, 90),
        placement: PopupPlacement.atPointer,
      );
      window.updateLayout();

      expect(window.overlay.arrowPoints, isEmpty);
      expect(window.overlay.popupRect, const Rect.fromLTWH(80, 90, 40, 20));
    });

    test('the arrow is drawn with the colors of the surface', () async {
      final window = Window(
        width: 200,
        height: 200,
        content: Label(text: 'Base'),
      );
      await window.show();
      window.overlay.arrowSize = 8;
      window.overlay.open(
        _SurfaceControl(const Size(40, 20)),
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final paths = renderer.commands.whereType<DrawPathCommand>().toList();
      // The arrow is a triangle with the frame of it and the fill of it.
      expect(paths.length, 2);
      expect(paths.first.paint.color, const Color(0xFF112233));
      expect(paths.last.paint.color, const Color(0xFF445566));
    });

    test(
      'the arrow points at the middle of the part of the owner that the popup covers',
      () async {
        final window = Window(
          width: 400,
          height: 200,
          content: Label(text: 'Base'),
        );
        await window.show();
        window.overlay.arrowSize = 8;
        // The owner is much wider than the popup, so the arrow stands at the
        // middle of the popup and not at the edge of it.
        window.overlay.open(
          _FixedControl(const Size(40, 20)),
          ownerArea: const Rect.fromLTWH(10, 10, 200, 20),
        );
        window.updateLayout();

        expect(window.overlay.popupRect, const Rect.fromLTWH(10, 38, 40, 20));
        expect(window.overlay.arrowPoints.first, const Point(30, 30));
      },
    );

    test(
      'the frame of the popup goes on into the slants of the arrow',
      () async {
        final window = Window(
          width: 200,
          height: 200,
          content: Label(text: 'Base'),
        );
        await window.show();
        window.overlay.arrowSize = 8;
        window.overlay.open(
          _SurfaceControl(const Size(40, 20)),
          ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
        );
        window.updateLayout();

        final renderer = RecordingDrawingContext();
        window.renderFrame(renderer);

        final paths = renderer.commands.whereType<DrawPathCommand>().toList();
        expect(paths.length, 2);
        final outline = _pointsOf(paths.first.path);
        final fill = _pointsOf(paths.last.path);
        // The outline of the arrow stands on the edge of the popup: its base is
        // half of the frame below the edge, so the frame of the popup and the
        // frame of the arrow are one frame.
        expect(outline[1].x, closeTo(21.5, 0.01));
        expect(outline[1].y, closeTo(38.5, 0.01));
        expect(outline[2].x, closeTo(38.5, 0.01));
        expect(outline[2].y, closeTo(38.5, 0.01));
        // The fill of the arrow stands inside the outline, so the frame of the
        // arrow is the band between them: the distance between the slants is
        // the width of the frame of the popup.
        expect(fill[0].y, greaterThan(outline[0].y));
        expect(
          _distanceToLine(fill[0], outline[0], outline[1]),
          closeTo(1, 0.01),
        );
      },
    );

    test('a click on the arrow does not close the popup', () async {
      final window = Window(
        width: 200,
        height: 200,
        content: Label(text: 'Base'),
      );
      await window.show();
      window.overlay.arrowSize = 8;
      window.overlay.open(
        _FixedControl(const Size(40, 20)),
        ownerArea: const Rect.fromLTWH(10, 10, 50, 20),
      );
      window.updateLayout();

      // The arrow stands between the owner and the popup.
      window.dispatchPointerDown(const Point(31, 33));

      expect(window.overlay.isOpen, isTrue);
    });
  });
}

/// The points of the path of a triangle.
List<Point> _pointsOf(Path path) => path.commands
    .where((command) => command.type != PathCommandType.close)
    .map((command) => Point(command.x1, command.y1))
    .toList();

/// The distance from the point to the line through the two points.
double _distanceToLine(Point point, Point first, Point second) {
  final dx = second.x - first.x;
  final dy = second.y - first.y;
  final length = math.sqrt(dx * dx + dy * dy);
  if (length <= 0) return 0;
  final cross = dx * (point.y - first.y) - dy * (point.x - first.x);
  return (cross / length).abs();
}

/// A control that stands on a surface of its own.
final class _SurfaceControl extends Control implements PopupSurface {
  _SurfaceControl(this.size);

  final Size size;

  @override
  bool get isFocusable => false;

  @override
  Size measureCore(Size availableSize) => size;

  @override
  Color get surfaceColor => const Color(0xFF445566);

  @override
  Color get surfaceBorderColor => const Color(0xFF112233);

  @override
  double get surfaceBorderWidth => 1;
}

final class _FixedControl extends Control {
  _FixedControl(this.size, {this.onPointerDown});

  final Size size;
  final void Function()? onPointerDown;

  @override
  bool get isFocusable => false;

  @override
  Size measureCore(Size availableSize) => size;

  @override
  void renderCore(DrawingContext context) {
    context.drawRect(bounds, const Paint(Color(0xFF808080)));
  }

  @override
  void onMounted() {
    if (onPointerDown == null) return;
    addHandler(UIElement.pointerDown, (sender, args) => onPointerDown!());
  }
}
