import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('Separator', () {
    test('the separator draws a line', () async {
      final separator = Separator();
      final window = Window(
        width: 200,
        height: 40,
        content: StackPanel(children: [separator]),
      );
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final lines = renderer.commands.whereType<DrawLineCommand>().toList();
      expect(lines, hasLength(1));
      expect(lines.first.strokeWidth, Separator.defaultThickness);
    });

    test('the horizontal line spans the width of the control', () {
      final separator = Separator();
      final window = Window(
        width: 200,
        height: 40,
        content: StackPanel(children: [separator]),
      );
      window.updateLayout();

      expect(separator.lineStart.x, separator.bounds.left);
      expect(separator.lineEnd.x, separator.bounds.right);
      expect(
        separator.lineStart.y,
        separator.bounds.top + separator.bounds.height / 2,
      );
      expect(separator.lineEnd.y, separator.lineStart.y);
    });

    test('the vertical line spans the height of the control', () {
      final separator = Separator(orientation: Orientation.vertical);
      final window = Window(width: 200, height: 100, content: separator);
      window.updateLayout();

      expect(separator.lineStart.y, separator.bounds.top);
      expect(separator.lineEnd.y, separator.bounds.bottom);
      expect(
        separator.lineStart.x,
        separator.bounds.left + separator.bounds.width / 2,
      );
      expect(separator.lineEnd.x, separator.lineStart.x);
    });

    test('the measure of the control holds the thickness of the line', () {
      final separator = Separator(thickness: 3);

      final size = separator.measure(const Size(200, 100));
      expect(size.height, 3);
      expect(size.width, 200);

      final vertical = Separator(
        orientation: Orientation.vertical,
        thickness: 3,
      );
      final verticalSize = vertical.measure(const Size(200, 100));
      expect(verticalSize.width, 3);
      expect(verticalSize.height, 100);
    });

    test(
      'the thickness and the color of the line are the properties',
      () async {
        final separator = Separator(
          thickness: 4,
          color: const Color(0xFF112233),
        );
        final window = Window(
          width: 200,
          height: 40,
          content: StackPanel(children: [separator]),
        );
        await window.show();
        window.updateLayout();
        final renderer = RecordingDrawingContext();

        window.renderFrame(renderer);

        final line = renderer.commands.whereType<DrawLineCommand>().single;
        expect(line.strokeWidth, 4);
        expect(line.paint.color.value, 0xFF112233);
      },
    );

    test('the line follows the changed direction and color', () async {
      final separator = Separator();
      final window = Window(
        width: 200,
        height: 40,
        content: StackPanel(children: [separator]),
      );
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);
      final first = renderer.commands.whereType<DrawLineCommand>().single;

      separator.orientation = Orientation.vertical;
      separator.color = const StateValue.constant(Color(0xFF445566));
      window.renderFrame(renderer);
      final last = renderer.commands.whereType<DrawLineCommand>().last;

      expect(last, isNot(same(first)));
      expect(last.paint.color.value, 0xFF445566);
      expect(last.from.x, separator.bounds.left + separator.bounds.width / 2);
    });

    test('the semantics of the control carry the role', () {
      final separator = Separator();

      final tree = SemanticsTree.fromElement(separator);
      final node = tree.nodeFor(separator)!;

      expect(node.role, SemanticsRole.separator);
    });

    test('the separator does not take the focus', () {
      final separator = Separator();
      final window = Window(
        width: 200,
        height: 40,
        content: StackPanel(children: [separator]),
      );
      window.updateLayout();

      expect(separator.isFocusable, isFalse);
    });
  });
}
