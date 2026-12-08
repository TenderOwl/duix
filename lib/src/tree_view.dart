import 'dart:math' as math;

import 'controllers/event_controller.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'item_pointer.dart';
import 'item_signals.dart';
import 'items_control.dart';
import 'label.dart';
import 'list_model.dart';
import 'path.dart';
import 'properties.dart';
import 'selection_model.dart';
import 'state_value.dart';
import 'tree_node.dart';
import 'ui_element.dart';

/// A tree of the nodes of a choice.
///
/// The tree shows the nodes of the tree one under another and holds the
/// chosen node. A node with children stands out with a marker: the marker
/// opens the node and closes it again, and the children of the node stand
/// under it with their own level.
///
/// The tree keeps the focus: the arrows walk through the visible nodes, the
/// right arrow opens the node and the left arrow closes it, the space bar
/// opens and closes the node that stands out, and Enter chooses it.
///
/// The tree tells about what happens with the nodes: a node is clicked,
/// double-clicked or chosen, and a node with children is opened or closed.
/// The node is chosen by the keyboard and by a double click, the way a
/// desktop toolkit does it; a program that wants another behavior sets
/// [activateOnSingleClick] and hears the click and the double click apart.
final class TreeView<T> extends ItemsControl<TreeNode<T>>
    with ItemSignals<TreeNode<T>>, ItemPointer<TreeNode<T>>
    implements SelectionSource {
  TreeView({
    List<TreeNode<T>> nodes = const [],
    ItemTemplate<TreeNode<T>>? nodeTemplate,
    SelectionModel? selectionModel,
    void Function(TreeNode<T> node)? onItemActivated,
    void Function(TreeNode<T> node)? onItemClicked,
    void Function(TreeNode<T> node)? onItemDoubleClicked,
    void Function(TreeNode<T> node)? onItemExpanded,
    void Function(TreeNode<T> node)? onItemCollapsed,
  }) : _nodes = List<TreeNode<T>>.of(nodes),
       _nodeTemplate = nodeTemplate,
       _selectionModel = selectionModel ?? SelectionModel() {
    itemTemplate = _rowTemplate;
    _selectionModel.addSelectionChangedListener(_selectionChanged);
    _selectionModel.source = this;
    if (onItemActivated != null) addItemActivatedHandler(onItemActivated);
    if (onItemClicked != null) addItemClickedHandler(onItemClicked);
    if (onItemDoubleClicked != null) {
      addItemDoubleClickedHandler(onItemDoubleClicked);
    }
    if (onItemExpanded != null) addItemExpandedHandler(onItemExpanded);
    if (onItemCollapsed != null) addItemCollapsedHandler(onItemCollapsed);
    initItemPointer();
    addController(
      EventController(phase: EventPhase.target)
        ..addHandler(UIElement.keyDown, _keyDown),
    );
    _syncItems();
  }

  /// The color of the background of the chosen node.
  static const defaultSelectionColor = StateValue.constant(Color(0x33007AFF));

  /// The color of the marker of a node with children.
  static const defaultMarkerColor = StateValue.constant(Color(0xFF000000));

  /// The room every level of the tree takes.
  static const double indentWidth = 16;

  /// The room the marker of a node takes.
  static const double markerWidth = 16;

  /// The size of the marker of a node.
  static const double markerSize = 9;

  /// The color of the background of the chosen node.
  ///
  /// The value holds the background in every state of the tree, so a theme
  /// can tell how the chosen node looks under the pointer.
  static const selectionColorProperty =
      DuiProperty<TreeView, StateValue<Color>>(
        name: 'selectionColor',
        defaultValue: defaultSelectionColor,
        affectsPaint: true,
      );

  /// The color of the background of the row under the pointer.
  static const hoverColorProperty = DuiProperty<TreeView, StateValue<Color>>(
    name: 'hoverColor',
    defaultValue: ItemPointer.defaultHoverColor,
    affectsPaint: true,
  );

  /// The color of the background of the row under the pointer.
  ///
  /// The value holds the color in every state of the tree, so a theme can tell
  /// how the row under the pointer looks.
  @override
  StateValue<Color> get hoverColor =>
      getValue<StateValue<Color>>(hoverColorProperty);
  @override
  set hoverColor(StateValue<Color> value) =>
      setValue(hoverColorProperty, value);

  /// The color of the marker of a node with children.
  ///
  /// The value holds the color of the marker in every state of the tree.
  static const markerColorProperty = DuiProperty<TreeView, StateValue<Color>>(
    name: 'markerColor',
    defaultValue: defaultMarkerColor,
    affectsPaint: true,
  );

  /// Whether a single click chooses the node.
  ///
  /// The property is off by default: a node is chosen by the keyboard or by
  /// a double click, the way a desktop toolkit does it.
  static const activateOnSingleClickProperty = DuiProperty<TreeView, bool>(
    name: 'activateOnSingleClick',
    defaultValue: false,
  );

  List<TreeNode<T>> _nodes;
  ItemTemplate<TreeNode<T>>? _nodeTemplate;
  SelectionModel _selectionModel;
  final _expanded = <TreeNode<T>>{};
  final _visible = <TreeNode<T>>[];
  final _changedListeners = <ItemsChangedListener>[];
  final _expandedHandlers = <void Function(TreeNode<T> node)>[];
  final _collapsedHandlers = <void Function(TreeNode<T> node)>[];

  /// The roots of the tree.
  List<TreeNode<T>> get nodes => List<TreeNode<T>>.unmodifiable(_nodes);
  set nodes(List<TreeNode<T>> value) {
    _nodes = List<TreeNode<T>>.of(value);
    _syncItems();
  }

  /// The template that draws the row of a node.
  ///
  /// The template gets the node, so a program can show the value of the node
  /// and knows the children of the node.
  ItemTemplate<TreeNode<T>>? get nodeTemplate => _nodeTemplate;
  set nodeTemplate(ItemTemplate<TreeNode<T>>? value) {
    if (identical(_nodeTemplate, value)) return;
    _nodeTemplate = value;
    rebuildItems();
  }

  /// The model of the chosen node.
  @override
  SelectionModel get selectionModel => _selectionModel;
  set selectionModel(SelectionModel value) {
    if (identical(_selectionModel, value)) return;
    _selectionModel.removeSelectionChangedListener(_selectionChanged);
    _selectionModel = value;
    value.addSelectionChangedListener(_selectionChanged);
    value.source = this;
    invalidatePaint();
  }

  /// The nodes the tree shows.
  List<TreeNode<T>> get visibleNodes =>
      List<TreeNode<T>>.unmodifiable(_visible);

  /// The chosen node.
  TreeNode<T>? get selectedNode {
    final index = _selectionModel.selectedIndex;
    if (index < 0 || index >= _visible.length) return null;
    return _visible[index];
  }

  /// The color of the background of the chosen node.
  StateValue<Color> get selectionColor =>
      getValue<StateValue<Color>>(selectionColorProperty);
  set selectionColor(StateValue<Color> value) =>
      setValue(selectionColorProperty, value);

  /// The color of the background of the chosen node that fits the state of the
  /// tree right now.
  Color get resolvedSelectionColor =>
      selectionColor.resolve(state) ??
      defaultSelectionColor.resolve(state) ??
      const Color(0x33007AFF);

  /// The color of the marker of a node with children.
  StateValue<Color> get markerColor =>
      getValue<StateValue<Color>>(markerColorProperty);
  set markerColor(StateValue<Color> value) =>
      setValue(markerColorProperty, value);

  /// The color of the marker that fits the state of the tree right now.
  Color get resolvedMarkerColor =>
      markerColor.resolve(state) ??
      defaultMarkerColor.resolve(state) ??
      const Color(0xFF000000);

  /// Whether a single click chooses the node.
  ///
  /// The property is off by default: a node is chosen by the keyboard or by
  /// a double click, the way a desktop toolkit does it.
  @override
  bool get activateOnSingleClick => getValue(activateOnSingleClickProperty);
  @override
  set activateOnSingleClick(bool value) =>
      setValue(activateOnSingleClickProperty, value);

  /// Whether the node stands open.
  bool isExpanded(TreeNode<T> node) => _expanded.contains(node);

  /// Opens the node: its children stand under it.
  void expand(TreeNode<T> node) {
    if (!node.hasChildren || _expanded.contains(node)) return;
    _expanded.add(node);
    emitItemExpanded(node);
    _syncItems();
  }

  /// Closes the node: its children go away.
  void collapse(TreeNode<T> node) {
    if (!_expanded.contains(node)) return;
    _expanded.remove(node);
    emitItemCollapsed(node);
    _syncItems();
  }

  /// Opens the node when it is closed and closes it when it is open.
  void toggle(TreeNode<T> node) {
    if (_expanded.contains(node)) {
      collapse(node);
    } else {
      expand(node);
    }
  }

  /// Opens every node of the tree.
  void expandAll() {
    for (final node in _nodes) {
      _expandAll(node);
    }
    _syncItems();
  }

  /// Closes every node of the tree.
  void collapseAll() {
    for (final node in _expanded.toList().reversed) {
      _expanded.remove(node);
      emitItemCollapsed(node);
    }
    _syncItems();
  }

  void _expandAll(TreeNode<T> node) {
    if (!node.hasChildren) return;
    if (_expanded.add(node)) emitItemExpanded(node);
    for (final child in node.children) {
      _expandAll(child);
    }
  }

  /// Adds a handler that runs when a node stands open.
  void addItemExpandedHandler(void Function(TreeNode<T> node) handler) =>
      _expandedHandlers.add(handler);

  /// Removes a handler that runs when a node stands open.
  void removeItemExpandedHandler(void Function(TreeNode<T> node) handler) =>
      _expandedHandlers.remove(handler);

  /// Adds a handler that runs when a node is closed.
  void addItemCollapsedHandler(void Function(TreeNode<T> node) handler) =>
      _collapsedHandlers.add(handler);

  /// Removes a handler that runs when a node is closed.
  void removeItemCollapsedHandler(void Function(TreeNode<T> node) handler) =>
      _collapsedHandlers.remove(handler);

  /// Tells that a node stands open.
  void emitItemExpanded(TreeNode<T> node) {
    for (final handler in List<void Function(TreeNode<T> node)>.of(
      _expandedHandlers,
    )) {
      handler(node);
    }
  }

  /// Tells that a node is closed.
  void emitItemCollapsed(TreeNode<T> node) {
    for (final handler in List<void Function(TreeNode<T> node)>.of(
      _collapsedHandlers,
    )) {
      handler(node);
    }
  }

  /// The tree keeps the focus, so the keyboard walks through its nodes.
  @override
  bool get isFocusable => true;

  /// The ring of the focus stands around the chosen node.
  @override
  Rect get focusRingBounds {
    final index = _selectionModel.selectedIndex;
    if (index < 0) return bounds;
    return elementAt(index)?.bounds ?? bounds;
  }

  @override
  int get count => _visible.length;

  @override
  void addItemsChangedListener(ItemsChangedListener listener) =>
      _changedListeners.add(listener);

  @override
  void removeItemsChangedListener(ItemsChangedListener listener) =>
      _changedListeners.remove(listener);

  UIElement _rowTemplate(TreeNode<T> node) {
    final template = _nodeTemplate ?? _defaultNodeTemplate;
    return _TreeRow<T>(node: node, content: template(node));
  }

  static UIElement _defaultNodeTemplate<S>(TreeNode<S> node) =>
      Label(text: '${node.value}');

  /// Shows the nodes the tree holds now.
  void _syncItems() {
    final previous = List<TreeNode<T>>.of(_visible);
    final current = _computeVisible();
    _visible
      ..clear()
      ..addAll(current);
    itemsSource = current;
    final event = _difference(previous, current);
    if (event != null) {
      for (final listener in List<ItemsChangedListener>.of(_changedListeners)) {
        listener(event);
      }
    }
  }

  List<TreeNode<T>> _computeVisible() {
    final result = <TreeNode<T>>[];
    for (final node in _nodes) {
      _collect(node, result);
    }
    return result;
  }

  void _collect(TreeNode<T> node, List<TreeNode<T>> into) {
    into.add(node);
    if (!_expanded.contains(node)) return;
    for (final child in node.children) {
      _collect(child, into);
    }
  }

  /// What changed between the two lists of the visible nodes.
  ItemsChangedEvent? _difference(
    List<TreeNode<T>> previous,
    List<TreeNode<T>> current,
  ) {
    var index = 0;
    while (index < previous.length &&
        index < current.length &&
        identical(previous[index], current[index])) {
      index++;
    }
    final removed = previous.length - index;
    final added = current.length - index;
    if (removed == 0 && added == 0) return null;
    return ItemsChangedEvent(index: index, removed: removed, added: added);
  }

  void _selectionChanged(
    SelectionModel model,
    List<int> added,
    List<int> removed,
  ) {
    invalidatePaint();
  }

  /// The tree answers the press on the row.
  ///
  /// The marker of the node opens the node and closes it again, and the press
  /// on it does not choose the node. The press on the row itself chooses the
  /// node.
  @override
  bool onItemPressed(int index, PointerEventArgs args) {
    final element = elementAt(index);
    if (element is _TreeRow<T> && element.isOnMarker(args.position)) {
      toggle(element.node);
      return false;
    }
    return super.onItemPressed(index, args);
  }

  /// The node at the index of the visible nodes.
  @override
  TreeNode<T>? itemAt(int index) {
    if (index < 0 || index >= _visible.length) return null;
    return _visible[index];
  }

  void _keyDown(Object sender, KeyEventArgs args) {
    if (!isEnabled || args.primaryShortcutPressed) return;
    switch (args.key) {
      case 'up':
        _selectionModel.moveSelection(-1);
      case 'down':
        _selectionModel.moveSelection(1);
      case 'home':
        _selectionModel.selectFirst();
      case 'end':
        _selectionModel.selectLast();
      case 'left':
        _closeOrGoToParent();
      case 'right':
        _openOrGoToChild();
      case 'space':
        _toggleSelected();
      case 'enter':
        _activateSelected();
      default:
        return;
    }
    args.handled = true;
  }

  void _closeOrGoToParent() {
    final node = selectedNode;
    if (node == null) return;
    if (isExpanded(node)) {
      collapse(node);
      return;
    }
    final parent = node.parent;
    if (parent == null) return;
    final index = _visible.indexOf(parent);
    if (index >= 0) _selectionModel.select(index);
  }

  void _openOrGoToChild() {
    final node = selectedNode;
    if (node == null) return;
    if (node.hasChildren && !isExpanded(node)) {
      expand(node);
      return;
    }
    final children = node.children;
    if (children.isEmpty) return;
    final index = _visible.indexOf(children.first);
    if (index >= 0) _selectionModel.select(index);
  }

  void _toggleSelected() {
    final node = selectedNode;
    if (node == null || !node.hasChildren) return;
    toggle(node);
  }

  void _activateSelected() {
    final node = selectedNode;
    if (node == null) return;
    emitItemActivated(node);
  }

  @override
  void renderCore(DrawingContext context) {
    paintItemHover(context);
    final color = resolvedSelectionColor;
    for (final index in _selectionModel.selectedIndexes) {
      final element = elementAt(index);
      if (element == null) continue;
      context.drawRect(element.bounds, Paint(color));
    }
    for (var index = 0; index < containerCount; index++) {
      final element = elementAt(index);
      if (element is! _TreeRow<T>) continue;
      final node = element.node;
      if (!node.hasChildren) continue;
      context.drawPath(
        _markerPath(element.markerRect, isExpanded(node)),
        Paint(resolvedMarkerColor),
      );
    }
    super.renderCore(context);
  }

  /// The path of the marker of a node with children.
  Path _markerPath(Rect rect, bool isExpanded) {
    final path = Path();
    if (isExpanded) {
      path
        ..moveTo(Point(rect.left, rect.top + rect.height * 0.2))
        ..lineTo(
          Point(rect.left + rect.width / 2, rect.bottom - rect.height * 0.2),
        )
        ..lineTo(Point(rect.right, rect.top + rect.height * 0.2));
    } else {
      path
        ..moveTo(Point(rect.left + rect.width * 0.25, rect.top))
        ..lineTo(
          Point(rect.left + rect.width * 0.8, rect.top + rect.height / 2),
        )
        ..lineTo(Point(rect.left + rect.width * 0.25, rect.bottom));
    }
    return path;
  }

  @override
  void onDisposed() {
    _selectionModel.removeSelectionChangedListener(_selectionChanged);
    _selectionModel.source = null;
    _changedListeners.clear();
    _expandedHandlers.clear();
    _collapsedHandlers.clear();
    super.onDisposed();
  }
}

/// A row of the tree.
///
/// The row holds the content of the node and stands at the level of the node:
/// the deeper the node, the farther the row stands from the edge of the tree.
final class _TreeRow<T> extends Control {
  _TreeRow({required this.node, required this.content}) {
    content.attachToParent(this);
  }

  final TreeNode<T> node;
  final UIElement content;

  /// The room the level of the node takes.
  double get indent => node.depth * TreeView.indentWidth;

  /// The rectangle the marker of the node takes.
  Rect get markerRect {
    final size = TreeView.markerSize;
    return Rect.fromLTWH(
      bounds.left + indent,
      bounds.top + (bounds.height - size) / 2,
      size,
      size,
    );
  }

  /// Whether the position stands on the marker of the node.
  bool isOnMarker(Point position) => markerRect.contains(position);

  @override
  Iterable<UIElement> get logicalChildren => [content];

  @override
  void onMounted() {
    content.mountTo(window);
  }

  @override
  void onUnmounted() {
    content.mountTo(null);
  }

  @override
  Size measureCore(Size availableSize) {
    final left = indent + TreeView.markerWidth;
    final size = content.measure(
      Size(math.max(0.0, availableSize.width - left), double.infinity),
    );
    return Size(left + size.width, size.height);
  }

  @override
  void arrangeCore(Rect finalRect) {
    final left = indent + TreeView.markerWidth;
    content.arrange(
      Rect.fromLTWH(
        finalRect.left + left,
        finalRect.top,
        math.max(0.0, finalRect.width - left),
        finalRect.height,
      ),
    );
  }

  @override
  void renderCore(DrawingContext context) {
    content.render(context);
  }

  @override
  UIElement? hitTestCore(Point position) => content.hitTest(position);
}
