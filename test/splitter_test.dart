import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('Splitter', () {
    test('the panes stand side by side and share the room', () {
      final left = _FixedElement(const Size(100, 50));
      final right = _FixedElement(const Size(100, 50));
      final splitter = Splitter(children: [left, right]);

      _layout(splitter);

      // The room of the panes is the room of the splitter without the border.
      expect(left.bounds, const Rect.fromLTWH(0, 0, 96, 100));
      expect(right.bounds, const Rect.fromLTWH(104, 0, 96, 100));
      expect(splitter.paneSize(0), 96);
      expect(splitter.paneSize(1), 96);
    });

    test('the vertical splitter stands the panes one above another', () {
      final top = _FixedElement(const Size(100, 50));
      final bottom = _FixedElement(const Size(100, 50));
      final splitter = Splitter(
        orientation: Orientation.vertical,
        children: [top, bottom],
      );

      _layout(splitter);

      expect(top.bounds, const Rect.fromLTWH(0, 0, 200, 46));
      expect(bottom.bounds, const Rect.fromLTWH(0, 54, 200, 46));
    });

    test('the border between the panes moves with the pointer', () async {
      final left = _FixedElement(const Size(100, 50));
      final right = _FixedElement(const Size(100, 50));
      final splitter = Splitter(children: [left, right]);
      final window = Window(width: 200, height: 100, content: splitter);
      await window.show();
      window.updateLayout();

      // The border stands between the panes, so the pointer takes it there.
      window.dispatchPointerDown(const Point(100, 50));
      window.dispatchPointerMove(const Point(140, 50));
      window.dispatchPointerUp(const Point(140, 50));
      window.updateLayout();

      expect(left.bounds.width, closeTo(136, 0.01));
      expect(right.bounds.width, closeTo(56, 0.01));
      expect(right.bounds.left, closeTo(144, 0.01));
    });

    test('the size of a pane can be set by the program', () async {
      final left = _FixedElement(const Size(100, 50));
      final right = _FixedElement(const Size(100, 50));
      final splitter = Splitter(children: [left, right]);
      final window = Window(width: 200, height: 100, content: splitter);
      await window.show();
      window.updateLayout();

      splitter.setPaneSize(0, 120);
      window.updateLayout();

      expect(left.bounds.width, 120);
      expect(right.bounds.width, 72);
    });

    test('the panes keep their proportions when the room changes', () {
      final left = _FixedElement(const Size(100, 50));
      final right = _FixedElement(const Size(100, 50));
      final splitter = Splitter(children: [left, right]);

      _layout(splitter);
      expect(left.bounds.width, 96);

      _layout(splitter, const Size(400, 100));

      expect(left.bounds.width, 196);
      expect(right.bounds.width, 196);
    });

    test('a pane does not shrink below its smallest size', () async {
      final left = _FixedElement(const Size(100, 50));
      final right = _FixedElement(const Size(100, 50));
      final splitter = Splitter(children: [left, right]);
      final window = Window(width: 200, height: 100, content: splitter);
      await window.show();
      window.updateLayout();

      window.dispatchPointerDown(const Point(100, 50));
      window.dispatchPointerMove(const Point(0, 50));
      window.dispatchPointerUp(const Point(0, 50));
      window.updateLayout();

      expect(left.bounds.width, closeTo(Splitter.defaultMinPaneSize, 0.01));
      expect(right.bounds.width, closeTo(152, 0.01));
    });

    test('a pane that is added gets a border of its own', () {
      final left = _FixedElement(const Size(100, 50));
      final middle = _FixedElement(const Size(100, 50));
      final right = _FixedElement(const Size(100, 50));
      final splitter = Splitter(children: [left, right]);

      _layout(splitter);
      expect(left.bounds.width, 96);

      splitter.children.add(middle);
      _layout(splitter);

      // Two borders stand between the three panes now.
      expect(left.bounds.width, closeTo(61.33, 0.01));
      expect(right.bounds.width, closeTo(61.33, 0.01));
      expect(middle.bounds.width, closeTo(61.33, 0.01));
      expect(right.bounds.left, closeTo(69.33, 0.01));
      expect(middle.bounds.left, closeTo(138.66, 0.01));
    });

    test('the program hears about a pane that took another size', () async {
      final left = _FixedElement(const Size(100, 50));
      final right = _FixedElement(const Size(100, 50));
      final splitter = Splitter(children: [left, right]);
      final window = Window(width: 200, height: 100, content: splitter);
      await window.show();
      window.updateLayout();

      final resized = <int>[];
      splitter.addPaneResizedHandler((owner, index) => resized.add(index));

      window.dispatchPointerDown(const Point(100, 50));
      window.dispatchPointerMove(const Point(120, 50));
      window.dispatchPointerUp(const Point(120, 50));

      expect(resized, [0]);
    });

    test('the pointer over the border takes the shape of the resize', () async {
      final left = _FixedElement(const Size(100, 50));
      final right = _FixedElement(const Size(100, 50));
      final splitter = Splitter(children: [left, right]);
      final window = Window(width: 200, height: 100, content: splitter);
      await window.show();
      window.updateLayout();

      window.dispatchPointerMove(const Point(100, 50));
      expect(window.cursor, Cursor.resizeHorizontal);

      splitter.orientation = Orientation.vertical;
      window.updateLayout();
      window.dispatchPointerMove(const Point(100, 50));
      expect(window.cursor, Cursor.resizeVertical);
    });

    test('the pane that is not there is a mistake', () {
      final splitter = Splitter(children: [_FixedElement(const Size(10, 10))]);

      expect(() => splitter.paneSize(1), throwsRangeError);
      expect(() => splitter.setPaneSize(-1, 10), throwsRangeError);
    });
  });
}

void _layout(Splitter splitter, [Size available = const Size(200, 100)]) {
  splitter.measure(available);
  splitter.arrange(Rect.fromLTWH(0, 0, available.width, available.height));
}

final class _FixedElement extends UIElement {
  _FixedElement(this.size);

  final Size size;

  @override
  Size measureCore(Size availableSize) => size;
}
