import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// A widget of the size the program gives it.
final class _Box extends UIElement {
  _Box(this.width, this.height);

  final double width;
  final double height;

  @override
  Size measureCore(Size availableSize) => Size(width, height);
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

void main() {
  group('StackPanel', () {
    test('the children of a row never stand outside of it', () async {
      final first = _Box(60, 20);
      final second = _Box(60, 20);
      final third = _Box(60, 20);
      final panel = StackPanel(
        orientation: Orientation.horizontal,
        spacing: 8,
        children: [first, second, third],
      );
      final window = Window(width: 100, height: 100, content: panel);
      await window.show();
      window.updateLayout();

      // The row has no room for the third child, so it takes the room that is
      // left of the others, and nothing stands outside of the panel.
      expect(first.bounds.width, 60);
      expect(second.bounds.width, 32);
      expect(third.bounds.width, 0);
      expect(third.bounds.left, lessThanOrEqualTo(panel.bounds.right));
    });

    test('the children of a column never stand outside of it', () async {
      final first = _Box(60, 40);
      final second = _Box(60, 40);
      final panel = StackPanel(children: [first, second]);
      final window = Window(width: 200, height: 60, content: panel);
      await window.show();
      window.updateLayout();

      // The column has no room for the second child, so it takes the room
      // that is left of the first one.
      expect(first.bounds.height, 40);
      expect(second.bounds.height, 20);
      expect(second.bounds.bottom, lessThanOrEqualTo(panel.bounds.bottom));
    });

    test('the children of a panel keep their size when they fit', () async {
      final first = _Box(60, 20);
      final second = _Box(60, 20);
      final panel = StackPanel(
        orientation: Orientation.horizontal,
        spacing: 8,
        children: [first, second],
      );
      final window = Window(width: 200, height: 100, content: panel);
      await window.show();
      window.updateLayout();

      expect(first.bounds.width, 60);
      expect(second.bounds.width, 60);
      expect(second.bounds.left, first.bounds.right + 8);
    });

    test('the content of a box never stands outside of it', () async {
      final label = Label(text: 'A text that does not fit the box');
      final box = _FixedBox(label, const Size(40, 20));
      final window = Window(width: 200, height: 100, content: box);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      // The text of the label is cut by the edges of the box, so it never
      // stands outside of it.
      final clip = renderer.commands
          .whereType<PushClipRectCommand>()
          .map((command) => command.rect)
          .firstWhere((rect) => rect == label.bounds);
      expect(clip, label.bounds);
    });
  });
}
