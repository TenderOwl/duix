import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('Expander', () {
    test('the closed expander shows only the header', () async {
      final content = _FixedElement(const Size(100, 60));
      final expander = Expander(
        title: 'Details',
        child: content,
        animationDuration: Duration.zero,
      );
      final window = Window(width: 200, height: 200, content: expander);
      await window.show();
      window.updateLayout();

      expect(expander.isExpanded, isFalse);
      expect(expander.desiredSize.height, Expander.defaultHeaderHeight);
      expect(content.bounds.height, 0);

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(_rectsOf(renderer), isEmpty);
    });

    test('the title stands in the header', () async {
      final expander = Expander(
        title: 'Details',
        animationDuration: Duration.zero,
      );
      final window = Window(width: 200, height: 200, content: expander);
      await window.show();
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(
        renderer.commands.whereType<DrawTextCommand>().map((c) => c.text),
        contains('Details'),
      );
    });

    test('a click on the header opens the content', () async {
      final content = _FixedElement(const Size(100, 60));
      final expander = Expander(
        title: 'Details',
        child: content,
        animationDuration: Duration.zero,
      );
      final window = Window(width: 200, height: 200, content: expander);
      await window.show();
      window.updateLayout();

      window.dispatchPointerDown(const Point(10, 10));
      window.updateLayout();

      expect(expander.isExpanded, isTrue);
      expect(content.bounds.height, 172);

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(_rectsOf(renderer), hasLength(1));
    });

    test('a click on the content does not close it', () async {
      final content = _FixedElement(const Size(100, 60));
      final expander = Expander(
        title: 'Details',
        child: content,
        animationDuration: Duration.zero,
      );
      final window = Window(width: 200, height: 200, content: expander);
      await window.show();
      window.updateLayout();

      window.dispatchPointerDown(const Point(10, 10));
      window.updateLayout();
      window.dispatchPointerDown(const Point(10, 100));
      window.updateLayout();

      expect(expander.isExpanded, isTrue);
    });

    test('the keyboard opens the content', () async {
      final content = _FixedElement(const Size(100, 60));
      final expander = Expander(
        title: 'Details',
        child: content,
        animationDuration: Duration.zero,
      );
      final window = Window(width: 200, height: 200, content: expander);
      await window.show();
      window.updateLayout();
      expander.focus();

      window.dispatchKeyDown('enter');
      window.updateLayout();

      expect(expander.isExpanded, isTrue);
      expect(content.bounds.height, 172);
    });

    test('the program opens and closes the content', () async {
      final content = _FixedElement(const Size(100, 60));
      final expander = Expander(
        title: 'Details',
        child: content,
        animationDuration: Duration.zero,
      );
      final window = Window(width: 200, height: 200, content: expander);
      await window.show();
      window.updateLayout();

      expander.expand();
      window.updateLayout();
      expect(expander.isExpanded, isTrue);
      expect(expander.desiredSize.height, Expander.defaultHeaderHeight + 60);

      expander.collapse();
      window.updateLayout();
      expect(expander.isExpanded, isFalse);
      expect(expander.desiredSize.height, Expander.defaultHeaderHeight);
    });

    test('the program hears about the content that opened', () async {
      final expander = Expander(
        title: 'Details',
        animationDuration: Duration.zero,
      );
      final window = Window(width: 200, height: 200, content: expander);
      await window.show();
      window.updateLayout();

      final opened = <String>[];
      final closed = <String>[];
      expander.addExpandedHandler((owner) => opened.add(owner.title));
      expander.addCollapsedHandler((owner) => closed.add(owner.title));

      expander.expand();
      expander.collapse();

      expect(opened, ['Details']);
      expect(closed, ['Details']);
    });

    test('the content of the expander belongs to it alone', () async {
      final content = _FixedElement(const Size(100, 60));
      final expander = Expander(title: 'Details', child: content);
      final other = Expander(title: 'Other');
      final window = Window(width: 200, height: 200, content: expander);
      await window.show();

      expect(() => other.child = content, throwsStateError);
    });
  });
}

List<Rect> _rectsOf(RecordingDrawingContext renderer) => renderer.commands
    .whereType<DrawRectCommand>()
    .map((command) => command.rect)
    .toList();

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
