/// A node of a tree.
///
/// The node holds a value and its children. The node knows the node that
/// holds it, so a tree can tell the level of every node without walking the
/// tree again.
final class TreeNode<T> {
  TreeNode(this.value, {Iterable<TreeNode<T>> children = const []}) {
    for (final child in children) {
      addChild(child);
    }
  }

  /// The value of the node.
  final T value;

  final _children = <TreeNode<T>>[];
  TreeNode<T>? _parent;

  /// The children of the node.
  List<TreeNode<T>> get children => List<TreeNode<T>>.unmodifiable(_children);

  /// The node that holds this node.
  TreeNode<T>? get parent => _parent;

  /// Whether the node has children.
  bool get hasChildren => _children.isNotEmpty;

  /// The level of the node: the roots stand at the level zero.
  int get depth {
    var level = 0;
    var node = _parent;
    while (node != null) {
      level++;
      node = node._parent;
    }
    return level;
  }

  /// The number of the nodes under this node, the node itself aside.
  int get descendantCount {
    var count = 0;
    for (final child in _children) {
      count += 1 + child.descendantCount;
    }
    return count;
  }

  /// Takes a node into the tree under this node.
  ///
  /// A node that stands under another node leaves that node first.
  void addChild(TreeNode<T> child) {
    child._parent?.removeChild(child);
    child._parent = this;
    _children.add(child);
  }

  /// Takes a node out of the tree.
  void removeChild(TreeNode<T> child) {
    if (!_children.remove(child)) return;
    child._parent = null;
  }
}
