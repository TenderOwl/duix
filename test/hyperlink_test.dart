import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('Hyperlink', () {
    test('the measure of the control holds the size of the text', () {
      final link = Hyperlink(text: 'Hello', fontSize: 10);

      final size = link.measure(const Size(200, 100));

      expect(size.width, 5 * 10 * 0.6);
      expect(size.height, 10 * 1.3);
    });

    test('the link draws its text', () async {
      final link = Hyperlink(text: 'Docs');
      final window = Window(width: 200, height: 60, content: link);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().toList();
      expect(texts, hasLength(1));
      expect(texts.first.text, 'Docs');
    });

    test('the link underlines its text below the baseline', () async {
      final link = Hyperlink(text: 'Docs', fontSize: 10);
      final window = Window(width: 200, height: 60, content: link);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final line = renderer.commands.whereType<DrawLineCommand>().single;
      final textWidth = link.measure(const Size(200, 100)).width;
      expect(line.from.x, link.bounds.left);
      expect(line.to.x, link.bounds.left + textWidth);
      expect(line.from.y, link.bounds.top + 10 + 1);
      expect(line.to.y, line.from.y);
    });

    test('the link draws no underline when it is told not to', () async {
      final link = Hyperlink(text: 'Docs', isUnderlined: false);
      final window = Window(width: 200, height: 60, content: link);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      expect(renderer.commands.whereType<DrawLineCommand>(), isEmpty);
    });

    test('a click activates the link', () {
      var clicks = 0;
      final link = Hyperlink(text: 'Docs', onClick: () => clicks++);
      final window = Window(width: 200, height: 60, content: link);
      window.updateLayout();

      window.dispatchPointerDown(Point(10, 10));
      window.dispatchPointerUp(Point(10, 10));

      expect(clicks, 1);
    });

    test('Space and Enter activate a focused link exactly once', () {
      var clicks = 0;
      final link = Hyperlink(text: 'Docs', onClick: () => clicks++);
      final window = Window(content: link);
      link.focus();

      window.dispatchKeyDown('space');
      expect(clicks, 1);
      window.dispatchKeyDown('enter');
      expect(clicks, 2);
      window.dispatchKeyDown('a');
      window.dispatchKeyDown('space', controlPressed: true);
      expect(clicks, 2);
    });

    test('a disabled link does not activate', () {
      var clicks = 0;
      final link = Hyperlink(text: 'Docs', onClick: () => clicks++)
        ..isEnabled = false;
      final window = Window(width: 200, height: 60, content: link);
      window.updateLayout();

      window.dispatchPointerDown(Point(10, 10));
      window.dispatchPointerUp(Point(10, 10));
      link.focus();
      window.dispatchKeyDown('enter');

      expect(clicks, 0);
    });

    test('the link takes the focus under the pointer', () {
      final link = Hyperlink(text: 'Docs');
      final window = Window(width: 200, height: 60, content: link);
      window.updateLayout();

      window.dispatchPointerDown(Point(10, 10));

      expect(link.isFocused, isTrue);
      expect(link.state.pressed, isTrue);
    });

    test('the semantics of the link carry the role and the name', () {
      final link = Hyperlink(text: 'Docs');

      final tree = SemanticsTree.fromElement(link);
      final node = tree.nodeFor(link)!;

      expect(node.role, SemanticsRole.link);
      expect(node.name, 'Docs');
    });

    test('the color of the link follows the state of the control', () {
      final link = Hyperlink(text: 'Docs')
        ..color = StateValue(
          normal: const Color(0xFF112233),
          hovered: const Color(0xFF445566),
        );
      final window = Window(width: 200, height: 60, content: link);
      window.updateLayout();

      expect(link.resolvedColor.value, 0xFF112233);

      window.dispatchPointerMove(Point(10, 10));

      expect(link.resolvedColor.value, 0xFF445566);
    });

    test('the theme paints the link with its accent', () async {
      final link = Hyperlink(text: 'Docs');
      final window = Window(width: 200, height: 60, content: link)
        ..theme = aquaLightTheme;
      await window.show();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final text = renderer.commands.whereType<DrawTextCommand>().single;
      expect(text.color.value, 0xFF3B7DD8);
    });
  });
}
