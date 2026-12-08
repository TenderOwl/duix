import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('the signals of a list', () {
    test('a click tells the item and a double click chooses it', () {
      final model = ListModel<String>(['one', 'two']);
      final clicked = <String>[];
      final doubleClicked = <String>[];
      final activated = <String>[];
      final list = ListView<String>(
        model: model,
        onItemClicked: clicked.add,
        onItemDoubleClicked: doubleClicked.add,
        onItemActivated: activated.add,
      );
      final window = Window(width: 240, height: 200, content: list);
      window.updateLayout();

      window.dispatchPointerDown(Point(10, 25));

      window.dispatchPointerUp(Point(10, 25));

      expect(clicked, ['two']);
      expect(doubleClicked, isEmpty);
      expect(activated, isEmpty);

      window.dispatchPointerDown(Point(10, 25));

      window.dispatchPointerUp(Point(10, 25));

      expect(clicked, ['two']);
      expect(doubleClicked, ['two']);
      expect(activated, ['two']);
    });

    test('a single click chooses the item when the property is on', () {
      final model = ListModel<String>(['one', 'two']);
      final clicked = <String>[];
      final activated = <String>[];
      final list = ListView<String>(
        model: model,
        onItemClicked: clicked.add,
        onItemActivated: activated.add,
      )..activateOnSingleClick = true;
      final window = Window(width: 240, height: 200, content: list);
      window.updateLayout();

      window.dispatchPointerDown(Point(10, 25));

      window.dispatchPointerUp(Point(10, 25));

      expect(clicked, ['two']);
      expect(activated, ['two']);
    });

    test('a pair of clicks chooses the item once', () {
      final model = ListModel<String>(['one', 'two']);
      final activated = <String>[];
      final list = ListView<String>(
        model: model,
        onItemActivated: activated.add,
      );
      final window = Window(width: 240, height: 200, content: list);
      window.updateLayout();

      window.dispatchPointerDown(Point(10, 25));

      window.dispatchPointerUp(Point(10, 25));
      window.dispatchPointerDown(Point(10, 25));
      window.dispatchPointerUp(Point(10, 25));

      expect(activated, ['two']);
    });

    test('a pair of clicks chooses the item once with the property on', () {
      final model = ListModel<String>(['one', 'two']);
      final activated = <String>[];
      final list = ListView<String>(
        model: model,
        onItemActivated: activated.add,
      )..activateOnSingleClick = true;
      final window = Window(width: 240, height: 200, content: list);
      window.updateLayout();

      window.dispatchPointerDown(Point(10, 25));

      window.dispatchPointerUp(Point(10, 25));
      window.dispatchPointerDown(Point(10, 25));
      window.dispatchPointerUp(Point(10, 25));

      expect(activated, ['two']);
    });

    test('clicks at another place are told apart', () {
      final model = ListModel<String>(['one', 'two']);
      final doubleClicked = <String>[];
      final list = ListView<String>(
        model: model,
        onItemDoubleClicked: doubleClicked.add,
      );
      final window = Window(width: 240, height: 200, content: list);
      window.updateLayout();

      window.dispatchPointerDown(Point(10, 25));

      window.dispatchPointerUp(Point(10, 25));
      window.dispatchPointerDown(Point(10, 1));
      window.dispatchPointerUp(Point(10, 1));

      expect(doubleClicked, isEmpty);
    });

    test('the keyboard chooses the item', () {
      final model = ListModel<String>(['one', 'two']);
      final activated = <String>[];
      final list = ListView<String>(
        model: model,
        onItemActivated: activated.add,
      );
      final window = Window(width: 240, height: 200, content: list);
      list.focus();

      window.dispatchKeyDown('down');
      window.dispatchKeyDown('enter');

      expect(activated, ['one']);
    });

    test('the handler of a signal can be taken away', () {
      final model = ListModel<String>(['one', 'two']);
      final activated = <String>[];
      void handler(String item) => activated.add(item);
      final list = ListView<String>(model: model)
        ..addItemActivatedHandler(handler);
      final window = Window(width: 240, height: 200, content: list);
      window.updateLayout();

      list.removeItemActivatedHandler(handler);
      window.dispatchPointerDown(Point(10, 25));
      window.dispatchPointerUp(Point(10, 25));
      window.dispatchPointerDown(Point(10, 25));
      window.dispatchPointerUp(Point(10, 25));

      expect(activated, isEmpty);
    });
  });

  group('the signals of a tree', () {
    TreeNode<String> node() {
      final child = TreeNode<String>('child');
      final root = TreeNode<String>('root', children: [child]);
      return root;
    }

    test('a double click chooses the node', () async {
      final root = node();
      final clicked = <String>[];
      final doubleClicked = <String>[];
      final activated = <String>[];
      final tree = TreeView<String>(
        nodes: [root],
        onItemClicked: (n) => clicked.add(n.value),
        onItemDoubleClicked: (n) => doubleClicked.add(n.value),
        onItemActivated: (n) => activated.add(n.value),
      );
      final window = Window(width: 240, height: 200, content: tree);
      await window.show();
      window.updateLayout();
      final row = tree.elementAt(0)!;
      final place = Point(row.bounds.right - 4, row.bounds.top + 4);

      window.dispatchPointerDown(place);

      window.dispatchPointerUp(place);

      expect(clicked, ['root']);
      expect(activated, isEmpty);

      window.dispatchPointerDown(place);

      window.dispatchPointerUp(place);

      expect(doubleClicked, ['root']);
      expect(activated, ['root']);
    });

    test('a single click chooses the node when the property is on', () async {
      final root = node();
      final activated = <String>[];
      final tree = TreeView<String>(
        nodes: [root],
        onItemActivated: (n) => activated.add(n.value),
      )..activateOnSingleClick = true;
      final window = Window(width: 240, height: 200, content: tree);
      await window.show();
      window.updateLayout();
      final row = tree.elementAt(0)!;

      window.dispatchPointerDown(
        Point(row.bounds.right - 4, row.bounds.top + 4),
      );

      window.dispatchPointerUp(Point(row.bounds.right - 4, row.bounds.top + 4));

      expect(activated, ['root']);
    });

    test(
      'the tree tells when a node stands open and when it is closed',
      () async {
        final root = node();
        final expanded = <String>[];
        final collapsed = <String>[];
        final tree = TreeView<String>(
          nodes: [root],
          onItemExpanded: (n) => expanded.add(n.value),
          onItemCollapsed: (n) => collapsed.add(n.value),
        );
        final window = Window(width: 240, height: 200, content: tree);
        await window.show();
        window.updateLayout();

        tree.expand(root);
        expect(expanded, ['root']);
        expect(collapsed, isEmpty);

        tree.collapse(root);
        expect(expanded, ['root']);
        expect(collapsed, ['root']);
      },
    );

    test(
      'the tree tells when every node stands open and when it is closed',
      () async {
        final root = node();
        final child = root.children.first;
        final expanded = <String>[];
        final collapsed = <String>[];
        final tree = TreeView<String>(
          nodes: [root],
          onItemExpanded: (n) => expanded.add(n.value),
          onItemCollapsed: (n) => collapsed.add(n.value),
        );
        final window = Window(width: 240, height: 200, content: tree);
        await window.show();
        window.updateLayout();

        tree.expandAll();
        expect(expanded, ['root']);

        tree.collapseAll();
        expect(collapsed, ['root']);
        expect(child.parent, same(root));
      },
    );

    test('the marker of the node does not choose it', () async {
      final root = node();
      final activated = <String>[];
      final tree = TreeView<String>(
        nodes: [root],
        onItemActivated: (n) => activated.add(n.value),
      );
      final window = Window(width: 240, height: 200, content: tree);
      await window.show();
      window.updateLayout();
      final row = tree.elementAt(0)!;
      final marker = Rect.fromLTWH(
        row.bounds.left,
        row.bounds.top + (row.bounds.height - TreeView.markerSize) / 2,
        TreeView.markerSize,
        TreeView.markerSize,
      );
      final place = Point(
        marker.left + marker.width / 2,
        marker.top + marker.height / 2,
      );

      window.dispatchPointerDown(place);

      window.dispatchPointerUp(place);

      // The marker opens the node and does not choose it.
      expect(tree.isExpanded(root), isTrue);
      expect(activated, isEmpty);

      window.dispatchPointerDown(place);

      window.dispatchPointerUp(place);

      expect(tree.isExpanded(root), isFalse);
      expect(activated, isEmpty);
    });
  });
}
