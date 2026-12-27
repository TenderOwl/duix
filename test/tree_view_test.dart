import 'package:duix/dui.dart';
import 'package:test/test.dart';

TreeNode<String> _tree() {
  final child = TreeNode<String>('child');
  final root = TreeNode<String>('root', children: [child]);
  final other = TreeNode<String>('other');
  return root..addChild(other);
}

void main() {
  group('TreeNode', () {
    test('the node knows its children and its level', () {
      final child = TreeNode<String>('child');
      final root = TreeNode<String>('root', children: [child]);

      expect(root.children, [child]);
      expect(child.parent, same(root));
      expect(root.depth, 0);
      expect(child.depth, 1);
      expect(root.hasChildren, isTrue);
      expect(child.hasChildren, isFalse);
      expect(root.descendantCount, 1);
    });

    test('a node moves to another node', () {
      final child = TreeNode<String>('child');
      final root = TreeNode<String>('root', children: [child]);
      final other = TreeNode<String>('other');

      other.addChild(child);

      expect(root.children, isEmpty);
      expect(other.children, [child]);
      expect(child.parent, same(other));
    });
  });

  group('TreeView', () {
    test('the tree shows the roots and hides the children', () async {
      final tree = TreeView<String>(nodes: [_tree()]);
      final window = Window(width: 240, height: 200, content: tree);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().map(
        (c) => c.text,
      );
      expect(texts, ['root']);
      expect(tree.visibleNodes, hasLength(1));
    });

    test('opening a node shows its children', () async {
      final root = _tree();
      final tree = TreeView<String>(nodes: [root]);
      final window = Window(width: 240, height: 200, content: tree);
      await window.show();
      window.updateLayout();

      tree.expand(root);
      window.updateLayout();
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().map(
        (c) => c.text,
      );
      expect(texts, ['root', 'child', 'other']);
      expect(tree.visibleNodes, hasLength(3));
    });

    test('closing a node hides its children', () async {
      final root = _tree();
      final tree = TreeView<String>(nodes: [root]);
      final window = Window(width: 240, height: 200, content: tree);
      await window.show();
      window.updateLayout();
      tree.expand(root);
      window.updateLayout();

      tree.collapse(root);
      window.updateLayout();

      expect(tree.visibleNodes, hasLength(1));
    });

    test('the choice stays on its node when the tree opens', () async {
      final root = _tree();
      final tree = TreeView<String>(nodes: [root]);
      final window = Window(width: 240, height: 200, content: tree);
      await window.show();
      window.updateLayout();
      tree.selectionModel.select(0);
      tree.expand(root);
      window.updateLayout();

      expect(tree.selectedNode, same(root));
      expect(tree.selectionModel.selectedIndex, 0);
    });

    test('the arrows walk through the visible nodes', () async {
      final root = _tree();
      final tree = TreeView<String>(nodes: [root]);
      final window = Window(width: 240, height: 200, content: tree);
      await window.show();
      window.updateLayout();
      tree.expand(root);
      window.updateLayout();
      tree.focus();

      window.dispatchKeyDown('down');
      expect(tree.selectedNode?.value, 'root');

      window.dispatchKeyDown('down');
      expect(tree.selectedNode?.value, 'child');

      window.dispatchKeyDown('end');
      expect(tree.selectedNode?.value, 'other');
    });

    test(
      'the right arrow opens the node and the left arrow closes it',
      () async {
        final root = _tree();
        final tree = TreeView<String>(nodes: [root]);
        final window = Window(width: 240, height: 200, content: tree);
        await window.show();
        window.updateLayout();
        tree.focus();
        window.dispatchKeyDown('down');
        expect(tree.selectedNode?.value, 'root');

        window.dispatchKeyDown('right');
        expect(tree.isExpanded(root), isTrue);

        window.dispatchKeyDown('left');
        expect(tree.isExpanded(root), isFalse);
      },
    );

    test('the left arrow goes to the parent of the node', () async {
      final root = _tree();
      final tree = TreeView<String>(nodes: [root]);
      final window = Window(width: 240, height: 200, content: tree);
      await window.show();
      window.updateLayout();
      tree.expand(root);
      window.updateLayout();
      tree.focus();
      window.dispatchKeyDown('down');
      window.dispatchKeyDown('down');
      expect(tree.selectedNode?.value, 'child');

      window.dispatchKeyDown('left');

      expect(tree.selectedNode?.value, 'root');
    });

    test('the space bar opens and closes the node', () async {
      final root = _tree();
      final tree = TreeView<String>(nodes: [root]);
      final window = Window(width: 240, height: 200, content: tree);
      await window.show();
      window.updateLayout();
      tree.focus();
      window.dispatchKeyDown('down');

      window.dispatchKeyDown('space');
      expect(tree.isExpanded(root), isTrue);

      window.dispatchKeyDown('space');
      expect(tree.isExpanded(root), isFalse);
    });

    test('the enter key chooses the node', () async {
      final root = _tree();
      final chosen = <String>[];
      final tree = TreeView<String>(nodes: [root])
        ..addItemActivatedHandler((node) => chosen.add(node.value));
      final window = Window(width: 240, height: 200, content: tree);
      await window.show();
      window.updateLayout();
      tree.focus();
      window.dispatchKeyDown('down');

      window.dispatchKeyDown('enter');

      expect(chosen, ['root']);
    });

    test('a click on the marker opens the node', () async {
      final root = _tree();
      final tree = TreeView<String>(nodes: [root]);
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

      window.dispatchPointerDown(
        Point(marker.left + marker.width / 2, marker.top + marker.height / 2),
      );

      expect(tree.isExpanded(root), isTrue);
    });

    test('a click on the row chooses the node', () async {
      final root = _tree();
      final tree = TreeView<String>(nodes: [root]);
      final window = Window(width: 240, height: 200, content: tree);
      await window.show();
      window.updateLayout();
      final row = tree.elementAt(0)!;

      window.dispatchPointerDown(
        Point(row.bounds.right - 4, row.bounds.top + 4),
      );

      expect(tree.selectedNode, same(root));
      expect(tree.isExpanded(root), isFalse);
    });

    test('the tree opens every node and closes every node', () async {
      final root = _tree();
      final tree = TreeView<String>(nodes: [root]);
      final window = Window(width: 240, height: 200, content: tree);
      await window.show();
      window.updateLayout();

      tree.expandAll();
      expect(tree.visibleNodes, hasLength(3));

      tree.collapseAll();
      expect(tree.visibleNodes, hasLength(1));
    });

    test('the tree draws the marker and the chosen node', () async {
      final root = _tree();
      final tree = TreeView<String>(nodes: [root]);
      final window = Window(width: 240, height: 200, content: tree)
        ..theme = aquaLightTheme;
      await window.show();
      window.updateLayout();
      tree.selectionModel.select(0);
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      expect(renderer.commands.whereType<DrawPathCommand>(), isNotEmpty);
      final plates = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .toList();
      expect(
        plates.any((command) => command.paint.color.value == 0x14000000),
        isTrue,
        reason: 'The chosen node is marked.',
      );
    });

    test('the tree of the semantics is a list of the nodes', () async {
      final root = _tree();
      final tree = TreeView<String>(nodes: [root]);
      final window = Window(width: 240, height: 200, content: tree);
      await window.show();
      window.updateLayout();

      final node = window.semanticsTree.nodeFor(tree);

      expect(node, isNotNull);
      expect(node!.role, SemanticsRole.list);
      expect(node.children, hasLength(1));
    });
  });
}
