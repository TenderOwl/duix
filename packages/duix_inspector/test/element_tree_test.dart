import 'package:duix/dui.dart';
import 'package:duix_inspector/duix_inspector.dart';
import 'package:test/test.dart';

void main() {
  group('The tree of the elements', () {
    test('the tree holds the content and the layers of the window', () async {
      final window = Window(
        width: 300,
        height: 200,
        content: StackPanel(children: [Label(text: 'Hello')]),
      );
      await window.show();
      window.updateLayout();

      final roots = buildElementTree(window);

      expect(roots.length, 4);
      expect(roots.first.value, same(window.content));
      expect(roots[1].value, same(window.overlay));
      expect(roots[2].value, same(window.tooltipLayer));
      expect(roots[3].value, same(window.dialogLayer));
    });

    test('the node of an element holds the nodes of its children', () async {
      final label = Label(text: 'Hello');
      final panel = StackPanel(children: [label]);
      final window = Window(width: 300, height: 200, content: panel);
      await window.show();
      window.updateLayout();

      final root = buildElementNode(panel);

      expect(root.value, same(panel));
      expect(root.children.single.value, same(label));
    });

    test('the name of an element holds its type, id and classes', () {
      final label = Label(text: 'Hello')
        ..styleId = 'greeting'
        ..cssClasses = const ['title', 'muted'];

      expect(describeElement(label), 'Label #greeting .title .muted');
    });

    test('the name of an element tells that it is hidden', () {
      final label = Label(text: 'Hello')..isVisible = false;

      expect(describeElement(label), 'Label (hidden)');
    });

    test('the name of a part holds the name of the part', () {
      final area = TextArea(text: 'one\ntwo\nthree\nfour');
      final window = Window(width: 200, height: 40, content: area);
      window.updateLayout();

      final part = area.logicalChildren.whereType<TemplatePart>().first;

      expect(describeElement(part), 'TemplatePart "text"');
    });

    test('the node of an element is found in the tree', () async {
      final label = Label(text: 'Hello');
      final window = Window(
        width: 300,
        height: 200,
        content: StackPanel(children: [label]),
      );
      await window.show();
      window.updateLayout();
      final roots = buildElementTree(window);

      final node = findElementNode(roots, label);

      expect(node, isNotNull);
      expect(node!.value, same(label));
      expect(pathToNode(node).first.value, same(window.content));
    });
  });
}
