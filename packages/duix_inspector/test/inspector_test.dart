import 'package:duix/dui.dart';
import 'package:duix_inspector/duix_inspector.dart';
import 'package:test/test.dart';

/// A window with a button that counts its clicks.
final class _Counter {
  _Counter() {
    label = Label(text: 'Press me');
    button = Button(content: label, onClick: () => clicks++);
    window = Window(
      width: 300,
      height: 200,
      content: StackPanel(children: [button]),
    );
  }

  late final Label label;
  late final Button button;
  late final Window window;
  int clicks = 0;

  /// A place inside the button.
  Point get point => Point(
    button.bounds.left + 4,
    button.bounds.top + button.bounds.height / 2,
  );

  Future<void> show() async {
    await window.show();
    window.updateLayout();
  }
}

void main() {
  group('The inspector', () {
    test('the hotkey opens the inspector and closes it', () async {
      final counter = _Counter();
      await counter.show();
      final inspector = Inspector(target: counter.window);

      expect(inspector.isOpen, isFalse);

      counter.window.dispatchKeyDown('f12');
      expect(inspector.isOpen, isTrue);
      expect(inspector.window, isNotNull);

      counter.window.dispatchKeyDown('f12');
      expect(inspector.isOpen, isFalse);
    });

    test(
      'the hotkey opens the inspector when a text view holds the focus',
      () async {
        final editor = TextView();
        final window = Window(content: editor);
        await window.show();
        window.updateLayout();
        editor.focus();
        final inspector = Inspector(target: window);

        window.dispatchKeyDown('f12');

        expect(inspector.isOpen, isTrue);
      },
    );

    test('the hotkey of the inspector is taken off with detach', () async {
      final counter = _Counter();
      await counter.show();
      final inspector = Inspector(target: counter.window)..detach();

      counter.window.dispatchKeyDown('f12');

      expect(inspector.isOpen, isFalse);
    });

    test('the pick mode marks the element under the pointer', () async {
      final counter = _Counter();
      await counter.show();
      Inspector(target: counter.window).startPicking();

      counter.window.dispatchPointerMove(counter.point);
      counter.window.updateLayout();

      expect(counter.window.tooltipLayer.isVisible, isTrue);
      final highlight = counter.window.tooltipLayer.content;
      expect(highlight, isA<ElementHighlight>());
      expect(highlight!.bounds, counter.button.bounds);
    });

    test('the click of the pick mode chooses the element', () async {
      final counter = _Counter();
      await counter.show();
      final inspector = Inspector(target: counter.window)..startPicking();

      counter.window.dispatchPointerDown(counter.point);
      counter.window.dispatchPointerUp(counter.point);

      expect(inspector.isPicking, isFalse);
      expect(inspector.selectedElement, same(counter.button));
      // The press belongs to the inspector, so the program does not react.
      expect(counter.clicks, 0);
    });

    test('the chosen element is opened in the tree', () async {
      final counter = _Counter();
      await counter.show();
      final inspector = Inspector(target: counter.window);
      await inspector.open();
      inspector.startPicking();

      counter.window.dispatchPointerDown(counter.point);
      counter.window.dispatchPointerUp(counter.point);
      inspector.window!.updateLayout();

      expect(inspector.tree!.selectedNode?.value, same(counter.button));
    });

    test('the escape key ends the pick mode without a choice', () async {
      final counter = _Counter();
      await counter.show();
      final inspector = Inspector(target: counter.window)..startPicking();
      counter.button.focus();

      counter.window.dispatchKeyDown('escape');

      expect(inspector.isPicking, isFalse);
      expect(inspector.selectedElement, isNull);
      expect(counter.window.tooltipLayer.isVisible, isFalse);
    });

    test('the mark goes away when nothing is chosen', () async {
      final counter = _Counter();
      await counter.show();
      final inspector = Inspector(target: counter.window);

      inspector.select(counter.button);
      counter.window.updateLayout();
      expect(counter.window.tooltipLayer.isVisible, isTrue);

      inspector.select(null);
      counter.window.updateLayout();
      expect(counter.window.tooltipLayer.isVisible, isFalse);
    });

    test('the tree keeps the open nodes and the choice on refresh', () async {
      final counter = _Counter();
      await counter.show();
      final inspector = Inspector(target: counter.window);
      await inspector.open();
      final tree = inspector.tree!;
      final panel = tree.nodes.first;

      tree.expand(panel);
      inspector.select(counter.label, reveal: true);
      inspector.refresh();

      expect(tree.isExpanded(panel), isTrue);
      expect(tree.selectedNode?.value, same(counter.label));
    });

    test('the panel of the properties shows the chosen element', () async {
      final counter = _Counter();
      await counter.show();
      final inspector = Inspector(target: counter.window);
      await inspector.open();

      inspector.select(counter.button);
      final panel = inspector.properties!;

      expect(panel.element, same(counter.button));
      expect(panel.rowOf('isVisible'), isNotNull);

      panel.rowOf('isVisible')!.checkBox!.isChecked = false;

      expect(counter.button.isVisible, isFalse);
    });

    test(
      'the tree of the inspector holds the elements of the window',
      () async {
        final counter = _Counter();
        await counter.show();
        final inspector = Inspector(target: counter.window);
        await inspector.open();

        final node = findElementNode(inspector.tree!.nodes, counter.label);

        expect(node, isNotNull);
        expect(describeElement(node!.value), 'Label');
      },
    );
  });
}
