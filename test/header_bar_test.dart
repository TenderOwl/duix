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

    test('the widgets of the bar never stand on each other', () async {
      final start = box(200, 28);
      final end = box(120, 28);
      final bar = plainBar(start: [start], end: [end]);
      final window = Window(width: 300, height: 300, content: bar);
      await window.show();
      window.updateLayout();

      // The bar is too narrow for both slots, so the slot at the start gives
      // way to the slot at the end, and the widgets never stand on each other.
      expect(start.bounds.right, lessThanOrEqualTo(end.bounds.left));
      expect(
        end.bounds.right,
        bar.bounds.right - HeaderBar.defaultHorizontalPadding,
      );
    });

    test('a widget moves from one bar to another', () {
      final button = box(30, 28);
      final first = plainBar(start: [button]);
      final second = plainBar();
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [first, second]),
      );
      window.updateLayout();

      // The widget comes into the second bar while the first bar still holds
      // it, so it has to leave the first bar with all its rights.
      second.start = [button];
      window.updateLayout();

      expect(first.start, isEmpty);
      expect(second.start, [button]);
      expect(button.logicalParent, same(second));

      // And it can go back the same way.
      first.start = [button];
      window.updateLayout();

      expect(second.start, isEmpty);
      expect(first.start, [button]);
      expect(button.logicalParent, same(first));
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

    test('the buttons of the window are the round buttons of GNOME', () {
      final bar = HeaderBar();
      final window = Window(width: 400, height: 300, content: bar)
        ..platform = PlatformFamily.linux;
      window.updateLayout();

      // Linux keeps the buttons of the window on the right of the bar, and
      // they are the round buttons of GNOME.
      expect(bar.areControlsOnLeft, isFalse);
      expect(bar.areControlsRound, isTrue);

      final controls = bar.children.first;
      expect(
        controls.bounds.width,
        closeTo(
          HeaderBar.defaultControlsButtonSize * 3 +
              HeaderBar.defaultControlsButtonGap * 2 +
              HeaderBar.defaultControlsMargin,
          0.01,
        ),
      );
    });

    test('the round buttons of GNOME keep a room around them', () async {
      final bar = HeaderBar();
      final window = Window(width: 400, height: 300, content: bar)
        ..platform = PlatformFamily.linux;
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final controls = bar.children.first;
      final size = HeaderBar.defaultControlsButtonSize;
      final gap = HeaderBar.defaultControlsButtonGap;
      final middle = Point(
        controls.bounds.left + (size + gap) * 2 + size / 2,
        controls.bounds.top + controls.bounds.height / 2,
      );

      // The pointer holds the button that closes the window, so the plate of
      // it is a circle of the red of the system.
      window.dispatchPointerMove(middle);
      renderer.commands.clear();
      window.renderFrame(renderer);

      final plate = renderer.commands.whereType<DrawRoundedRectCommand>().where(
        (command) => command.paint.color == bar.controlsCloseHoverFill,
      );
      expect(plate, isNotEmpty);
      final rect = plate.first.rect;
      expect(rect.width, closeTo(size, 0.01));
      expect(plate.first.radiusX, closeTo(size / 2, 0.01));

      // The buttons keep a room between them and the frame of the window.
      expect(
        bar.bounds.right - rect.right,
        closeTo(HeaderBar.defaultControlsMargin, 0.01),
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
      expect(bar.background, const Color(0xFFF1F4F8));
      expect(bar.bottomBorderColor, const Color(0x1F000000));
      expect(bar.bottomBorderWidth, 1);
      expect(bar.controlsDividerColor, const Color(0x1F000000));
      expect(bar.controlsDividerOffset, 6);
      expect(bar.controlsDividerHeight, 14);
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

    test('the line under the bar runs across the whole bar', () async {
      final bar = plainBar(start: [box(60, 28)]);
      final window = Window(width: 400, height: 300, content: bar);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      // The line under the bar is a hairline of a pixel, and it runs from the
      // left edge of the bar to its right edge.
      final line = renderer.commands.whereType<DrawRectCommand>().where(
        (command) => command.paint.color == bar.bottomBorderColor,
      );
      expect(line, isNotEmpty);
      final rect = line.first.rect;
      expect(rect.left, closeTo(bar.bounds.left, 0.01));
      expect(rect.width, closeTo(bar.bounds.width, 0.01));
      expect(rect.height, closeTo(bar.bottomBorderWidth, 0.01));
      expect(rect.bottom, closeTo(bar.bounds.bottom, 0.01));
    });

    test('a thin line tells the tools of the bar from the buttons', () async {
      final end = box(40, 28);
      final bar = HeaderBar(end: [end])
        ..controlsDividerColor = const Color(0xFF000000);
      final window = Window(width: 400, height: 300, content: bar);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final divider = renderer.commands.whereType<DrawRectCommand>().where(
        (command) =>
            command.paint.color == const Color(0xFF000000) &&
            command.rect.width == 1,
      );
      expect(divider, isNotEmpty);
      final rect = divider.first.rect;
      // The line stands six pixels away from the last widget of the bar, and
      // it is a thin line in the middle of the height of the bar.
      expect(rect.left, closeTo(end.bounds.right + 6, 0.01));
      expect(rect.height, closeTo(14, 0.01));
      expect(
        rect.top + rect.height / 2,
        closeTo(bar.bounds.top + bar.bounds.height / 2, 0.01),
      );
    });

    test('a bar that keeps no line of its own draws no line', () async {
      final bar = plainBar(start: [box(60, 28)])
        ..bottomBorderColor = const Color(0x00000000);
      final window = Window(width: 400, height: 300, content: bar);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final line = renderer.commands.whereType<DrawRectCommand>().where(
        (command) => command.rect.height == bar.bottomBorderWidth,
      );
      expect(line, isEmpty);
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
