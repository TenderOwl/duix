import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('The header bar of a window', () {
    /// A widget of the bar that keeps the size the program gives it.
    UIElement box(double width, double height) => _Box(width, height);

    /// A bar without the buttons of the window, so the room of the slots is
    /// the room of the whole bar.
    HeaderBar plainBar({
      Iterable<UIElement> start = const [],
      UIElement? center,
      Iterable<UIElement> end = const [],
    }) => HeaderBar(
      start: start,
      center: center,
      end: end,
      controlsPlacement: WindowControlsPlacement.none,
    );

    test('the bar keeps its own height', () {
      final bar = HeaderBar();
      final window = Window(width: 400, height: 300, content: bar);
      window.updateLayout();

      expect(bar.bounds.height, HeaderBar.defaultHeight);
      expect(bar.bounds.width, 400);
    });

    test('the slots of the bar stand at the edges of it', () {
      final start = box(60, 28);
      final end = box(40, 28);
      final bar = plainBar(start: [start], end: [end]);
      final window = Window(width: 400, height: 300, content: bar);
      window.updateLayout();

      expect(
        start.bounds.left,
        bar.bounds.left + HeaderBar.defaultHorizontalPadding,
      );
      expect(
        end.bounds.right,
        bar.bounds.right - HeaderBar.defaultHorizontalPadding,
      );
    });

    test('the widget of the middle stands in the middle of the window', () {
      final start = box(120, 28);
      final center = box(80, 28);
      final end = box(40, 28);
      final bar = plainBar(start: [start], center: center, end: [end]);
      final window = Window(width: 400, height: 300, content: bar);
      window.updateLayout();

      // The slot at the start is wider than the slot at the end, and the
      // widget of the middle still stands in the middle of the window.
      expect(center.bounds.left, closeTo(160, 0.01));
    });

    test('the widget of the middle moves aside when the room is tight', () {
      final start = box(200, 28);
      final center = box(120, 28);
      final end = box(120, 28);
      final bar = plainBar(start: [start], center: center, end: [end]);
      final window = Window(width: 400, height: 300, content: bar);
      window.updateLayout();

      // The room between the slots is too small for the widget of the middle,
      // so it takes the room that is left and cuts its text.
      final room = center.bounds.right - center.bounds.left;
      expect(room, lessThan(120));
      expect(center.bounds.right, lessThanOrEqualTo(end.bounds.left));
    });

    test('the empty room of the bar drags the window', () {
      final button = box(60, 28);
      final bar = plainBar(start: [button]);
      final window = Window(width: 400, height: 300, content: bar);
      window.updateLayout();

      // The window names the room of the bar that the pointer takes the
      // window with, and the button of the bar takes no part of it.
      final regions = window.dragRegions;
      expect(regions, isNotEmpty);
      for (final region in regions) {
        final overlaps =
            region.right > button.bounds.left &&
            region.left < button.bounds.right;
        expect(overlaps, isFalse);
      }
    });

    test('the buttons of the window stand at the edge of the bar', () {
      final end = box(40, 28);
      final bar = HeaderBar(end: [end]);
      final window = Window(width: 400, height: 300, content: bar);
      window.updateLayout();

      // The system of the program keeps the buttons of the window on the
      // right, and the slot at the end of the bar stands before them.
      expect(bar.showsControls, isTrue);
      expect(bar.areControlsOnLeft, isFalse);
      expect(end.bounds.right, lessThan(bar.bounds.right));
    });

    test('the buttons of the window touch the frame of the window', () {
      final bar = HeaderBar();
      final window = Window(width: 400, height: 300, content: bar);
      window.updateLayout();

      // The block of the buttons of the window stands at the right edge of the
      // window and takes the whole height of the bar, so it touches the frame
      // of the window without a room around it.
      final controls = bar.children.first;
      expect(controls.bounds.right, bar.bounds.right);
      expect(controls.bounds.top, bar.bounds.top);
      expect(controls.bounds.height, bar.bounds.height);
      expect(controls.bounds.width, HeaderBar.defaultControlsButtonWidth * 3);
    });

    test('the room before the buttons of the window keeps its own size', () {
      final end = box(40, 28);
      final bar = HeaderBar(end: [end]);
      final window = Window(width: 400, height: 300, content: bar);
      window.updateLayout();

      // The widgets of the end of the bar stand a room away from the buttons
      // of the window, so the fill under the pointer does not touch them.
      final controls = bar.children.first;
      expect(
        controls.bounds.left - end.bounds.right,
        closeTo(HeaderBar.defaultControlsGap, 0.01),
      );
    });

    test('the bar may keep no buttons of the window', () {
      final bar = HeaderBar(controlsPlacement: WindowControlsPlacement.none);
      final window = Window(width: 400, height: 300, content: bar);
      window.updateLayout();

      expect(bar.showsControls, isFalse);
      expect(bar.bounds.width, 400);
    });

    test('the theme gives the bar its own look', () {
      final bar = HeaderBar();
      Window(content: bar).theme = tactileLightTheme;

      expect(bar.height, 36);
      expect(bar.horizontalPadding, 10);
      expect(bar.itemSpacing, 6);
      expect(bar.sectionGap, 12);
      expect(bar.controlHeight, 28);
      expect(bar.background, const Color(0xFFF3F4F6));
      expect(bar.bottomBorderColor, const Color(0x14000000));
      expect(bar.controlsHeight, 36);
      expect(bar.controlsButtonWidth, 46);
      expect(bar.controlsGap, 8);
      expect(bar.controlsIconSize, 10);
      expect(bar.controlsIconWidth, 1.2);
      expect(bar.controlsIconColor, const Color(0xFF1C1E21));
      expect(bar.controlsHoverFill, const Color(0x0F000000));
      expect(bar.controlsPressedFill, const Color(0x1A000000));
      expect(bar.controlsCloseHoverFill, const Color(0xFFC42B1C));
      expect(bar.controlsClosePressedFill, const Color(0xFFB22417));
    });
  });
}

/// A widget of the size the program gives it.
final class _Box extends UIElement {
  _Box(this.width, this.height);

  final double width;
  final double height;

  @override
  Size measureCore(Size availableSize) => Size(width, height);
}
