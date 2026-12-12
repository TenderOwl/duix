/// The tree of the elements of a window.
///
/// The tree holds every element of the window: the content and the layers that
/// stand above it — the popup, the hint and the dialog. An element keeps its
/// children in [UIElement.logicalChildren], so the tree of the inspector is
/// the tree the window lays out and draws.
library;

import 'package:duix/dui.dart';

/// The roots of the tree of a window.
///
/// The content comes first, and the layers of the window follow it: a dialog
/// that stands open is a child of its layer, so the tree shows where the
/// element lives.
List<TreeNode<UIElement>> buildElementTree(Window window) => [
  if (window.content != null) buildElementNode(window.content!),
  buildElementNode(window.overlay),
  buildElementNode(window.tooltipLayer),
  buildElementNode(window.dialogLayer),
];

/// The node of an element with the nodes of its children.
TreeNode<UIElement> buildElementNode(UIElement element) => TreeNode<UIElement>(
  element,
  children: element.logicalChildren.map(buildElementNode),
);

/// The name of an element in the tree.
///
/// The name holds the type of the element, the name of the part when the
/// element is a part of a control, the id and the classes of CSS, and the
/// state that the eye does not see: an element that is hidden or disabled says
/// so, so a tree shows why an element is not on the screen.
String describeElement(UIElement element) {
  final name = StringBuffer(element.runtimeType.toString());
  if (element is TemplatePart) name.write(' "${element.name}"');
  final id = element.styleId;
  if (id != null && id.isNotEmpty) name.write(' #$id');
  for (final cssClass in element.cssClasses) {
    name.write(' .$cssClass');
  }
  if (!element.isVisible) name.write(' (hidden)');
  if (!element.isEnabled) name.write(' (disabled)');
  return name.toString();
}

/// The node of the element in the tree, if the tree holds the element.
TreeNode<UIElement>? findElementNode(
  Iterable<TreeNode<UIElement>> roots,
  UIElement element,
) {
  for (final root in roots) {
    if (identical(root.value, element)) return root;
    final found = findElementNode(root.children, element);
    if (found != null) return found;
  }
  return null;
}

/// The nodes from the root of the tree to the node, the node itself included.
List<TreeNode<UIElement>> pathToNode(TreeNode<UIElement> node) {
  final path = <TreeNode<UIElement>>[];
  TreeNode<UIElement>? current = node;
  while (current != null) {
    path.insert(0, current);
    current = current.parent;
  }
  return path;
}
