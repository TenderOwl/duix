import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

Future<void> main(List<String> args) async {
  SdlSkiaHost? host;
  Application? application;
  Window? window;
  final smoke = args.contains('--smoke');

  try {
    host = await SdlSkiaHost.initialize(
      diagnosticsEnabled: args.contains('--diagnostics'),
    );

    // The tree of the folders.
    final root = TreeNode<String>(
      'File system',
      children: [
        TreeNode<String>(
          'Documents',
          children: [TreeNode<String>('Reports'), TreeNode<String>('Notes')],
        ),
        TreeNode<String>('Pictures'),
        TreeNode<String>('Music'),
      ],
    );

    final chosen = ObservableValue<String>('nothing');
    final doubleClicked = ObservableValue<String>('nothing');
    final opened = ObservableValue<String>('nothing');

    final tree = TreeView<String>(
      nodes: [root],
      nodeTemplate: (node) => Label(text: node.value, fontSize: 15),
      onItemDoubleClicked: (node) => doubleClicked.value = node.value,
      onItemExpanded: (node) => opened.value = node.value,
    );
    tree.addItemActivatedHandler((node) => chosen.value = node.value);

    application = Application(host: host);
    window = Window(
      title: 'DUI — TreeView',
      width: 460,
      height: 360,
      content: StackPanel(
        spacing: 12,
        padding: const EdgeInsets.all(24),
        children: [
          Label(text: 'TreeView', fontSize: 28),
          Label(
            text:
                'The tree shows the nodes of the tree and opens the nodes '
                'with children. The arrows walk through the visible nodes, '
                'the right arrow opens a node and the left arrow closes it. '
                'The press chooses the node and the release tells the click.',
            fontSize: 14,
            color: const Color(0xFF555555),
          ),
          tree,
          Label(fontSize: 14)..bind(
            Label.textProperty,
            chosen.map((value) => 'Chosen: $value').asBinding(),
          ),
          Label(fontSize: 14)..bind(
            Label.textProperty,
            doubleClicked.map((value) => 'Double clicked: $value').asBinding(),
          ),
          Label(fontSize: 14)..bind(
            Label.textProperty,
            opened.map((value) => 'Opened: $value').asBinding(),
          ),
        ],
      ),
    )..theme = blueprintTheme(isDark: false);

    if (smoke) {
      await host.showWindow(window);
      window.updateLayout();

      // The tree shows the roots and hides the children.
      if (tree.visibleNodes.length != 1) {
        throw StateError('The tree does not show only the roots.');
      }

      // The marker of the node opens it.
      final row = tree.elementAt(0)!;
      final marker = Rect.fromLTWH(
        row.bounds.left,
        row.bounds.top + (row.bounds.height - TreeView.markerSize) / 2,
        TreeView.markerSize,
        TreeView.markerSize,
      );
      final markerPlace = Point(
        marker.left + marker.width / 2,
        marker.top + marker.height / 2,
      );
      window.dispatchPointerDown(markerPlace);
      window.dispatchPointerUp(markerPlace);
      window.updateLayout();
      if (!tree.isExpanded(root)) {
        throw StateError('The click on the marker did not open the node.');
      }
      if (tree.visibleNodes.length != 4) {
        throw StateError('The opened node does not show its children.');
      }
      if (opened.value != 'File system') {
        throw StateError('The tree did not tell that the node stands open.');
      }

      // The arrows walk through the visible nodes.
      tree.focus();
      window.dispatchKeyDown('down');
      window.dispatchKeyDown('down');
      if (tree.selectedNode?.value != 'Documents') {
        throw StateError('The arrow did not walk to the second node.');
      }

      // The right arrow opens the node and the left arrow closes it.
      window.dispatchKeyDown('right');
      if (!tree.isExpanded(tree.selectedNode!)) {
        throw StateError('The right arrow did not open the node.');
      }
      window.dispatchKeyDown('left');
      if (tree.isExpanded(tree.selectedNode!)) {
        throw StateError('The left arrow did not close the node.');
      }

      // The enter key chooses the node.
      window.dispatchKeyDown('enter');
      if (chosen.value != 'Documents') {
        throw StateError('The enter key did not choose the node.');
      }

      // A double click chooses the node under the pointer.
      final openedRow = tree.elementAt(0)!;
      final place = Point(openedRow.bounds.right - 4, openedRow.bounds.top + 4);
      window.dispatchPointerDown(place);
      window.dispatchPointerUp(place);
      window.dispatchPointerDown(place);
      window.dispatchPointerUp(place);
      if (doubleClicked.value != 'File system') {
        throw StateError('The double click did not tell the node under it.');
      }
      if (chosen.value != 'File system') {
        throw StateError('The double click did not choose the node.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!host.isOpen(window)) {
        throw StateError(
          'The native window closed before the TreeView smoke ended.',
        );
      }
      print('Native TreeView smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
    final diagnostics = host.diagnosticsFor(window);
    if (diagnostics != null) print(diagnostics);
  } finally {
    host?.dispose();
  }
}
