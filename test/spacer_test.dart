import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('Spacer', () {
    test('the spacer takes no space of its own', () {
      final spacer = Spacer();

      expect(spacer.measure(const Size(200, 100)), Size.zero);
      expect(spacer.isExpanding, isTrue);
    });

    test('the spacer takes the leftover space of a vertical panel', () {
      final top = Label(text: 'top');
      final bottom = Label(text: 'bottom');
      final spacer = Spacer();
      final window = Window(
        width: 200,
        height: 100,
        content: StackPanel(children: [top, spacer, bottom]),
      );
      window.updateLayout();

      expect(top.bounds.top, 0);
      expect(bottom.bounds.bottom, 100, reason: 'the last child is at the end');
      expect(spacer.bounds.top, top.bounds.bottom);
      expect(spacer.bounds.bottom, bottom.bounds.top);
      expect(spacer.bounds.height, greaterThan(0));
    });

    test('the spacer takes the leftover space of a horizontal panel', () {
      final left = Label(text: 'left');
      final right = Label(text: 'right');
      final spacer = Spacer();
      final window = Window(
        width: 200,
        height: 100,
        content: StackPanel(
          orientation: Orientation.horizontal,
          children: [left, spacer, right],
        ),
      );
      window.updateLayout();

      expect(left.bounds.left, 0);
      expect(right.bounds.right, 200, reason: 'the last child is at the end');
      expect(spacer.bounds.left, left.bounds.right);
      expect(spacer.bounds.right, right.bounds.left);
      expect(spacer.bounds.width, greaterThan(0));
    });

    test('the spacers share the leftover space', () {
      final top = Label(text: 'top');
      final bottom = Label(text: 'bottom');
      final first = Spacer();
      final second = Spacer();
      final window = Window(
        width: 200,
        height: 100,
        content: StackPanel(children: [top, first, second, bottom]),
      );
      window.updateLayout();

      expect(first.bounds.height, closeTo(second.bounds.height, 0.001));
      expect(first.bounds.bottom, second.bounds.top);
      expect(bottom.bounds.bottom, 100);
    });

    test('a panel without a spacer leaves the free space at the end', () {
      final top = Label(text: 'top');
      final bottom = Label(text: 'bottom');
      final window = Window(
        width: 200,
        height: 100,
        content: StackPanel(children: [top, bottom]),
      );
      window.updateLayout();

      expect(top.bounds.top, 0);
      expect(bottom.bounds.bottom, lessThan(100));
    });

    test('an element that does not expand keeps its own size', () {
      final top = Label(text: 'top');
      final bottom = Label(text: 'bottom');
      final spacer = Spacer()..isExpanding = false;
      final window = Window(
        width: 200,
        height: 100,
        content: StackPanel(children: [top, spacer, bottom]),
      );
      window.updateLayout();

      expect(spacer.bounds.height, 0);
      expect(bottom.bounds.bottom, lessThan(100));
    });

    test('the spacer draws nothing', () async {
      final top = Label(text: 'top');
      final spacer = Spacer();
      final window = Window(
        width: 200,
        height: 100,
        content: StackPanel(children: [top, spacer]),
      );
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>();
      final shapes = renderer.commands.where(
        (command) => command is! DrawTextCommand,
      );
      expect(texts, hasLength(1));
      expect(shapes, isEmpty);
    });

    test('the spacer carries no meaning of its own', () {
      final spacer = Spacer();
      final label = Label(text: 'text');
      final panel = StackPanel(children: [label, spacer]);

      final tree = SemanticsTree.fromElement(panel);

      expect(tree.nodeFor(spacer), isNull);
      expect(tree.nodeFor(label), isNotNull);
    });
  });
}
