import 'dart:async';

import 'package:duix/dui.dart';

import 'element_highlight.dart';
import 'element_tree.dart';
import 'property_panel.dart';

/// The inspector of the tree of a window.
///
/// The inspector shows the tree of the elements of a window in a window of its
/// own and marks the chosen element in the window of the program. The hotkey
/// opens the inspector and closes it again, and the button of the pick mode
/// lets a person choose an element with the pointer: the element under the
/// pointer is marked while the pointer moves, and a click chooses it.
///
/// The window of the inspector holds the panel of the properties beside the
/// tree: the panel shows the properties of the chosen element, names the layer
/// every value comes from and writes a new value into the element at once, so
/// the window of the program shows the change while it is typed.
///
/// ```dart
/// final inspector = Inspector(target: window, application: application);
/// ```
///
/// The inspector takes the pointer of the target window only while the pick
/// mode stands: a press that comes while the inspector picks belongs to the
/// inspector, so the program under it does not react to the click.
final class Inspector {
  /// Creates an inspector of a window and binds its hotkey.
  ///
  /// The hotkey of the inspector runs in the target window: a press that
  /// nothing else handled opens the inspector and closes it again. The window
  /// of the inspector is shown by the application, so a program that has no
  /// application may still build the inspector and lay it out — a test does
  /// that.
  Inspector({
    required this.target,
    this.application,
    this.hotkey = defaultHotkey,
  }) {
    attach();
  }

  /// The hotkey that opens the inspector: F12.
  ///
  /// The key needs no modifier, so a text control that holds the focus takes
  /// nothing of it. Control+Shift+I, the key of the inspector of GTK, is taken
  /// by the text controls of the toolkit, which turn the italic on with every
  /// Control+I whatever the Shift key does.
  static const defaultHotkey = Hotkey('f12');

  /// The window the inspector shows.
  final Window target;

  /// The application that shows the window of the inspector.
  final Application? application;

  /// The hotkey that opens the inspector and closes it again.
  final Hotkey hotkey;

  Window? _window;
  TreeView<UIElement>? _tree;
  Label? _status;
  Button? _pickButton;
  PropertyPanel? _panel;
  ElementHighlight? _highlight;
  Rect? _highlightedBounds;
  UIElement? _selected;
  bool _isPicking = false;
  bool _isAttached = false;
  bool _isSyncingTree = false;
  Timer? _refreshTimer;

  late final Command _toggleCommand = CallbackCommand(
    name: 'inspector',
    onExecute: toggle,
  );

  late final EventController _pickController =
      EventController(phase: EventPhase.capture)
        ..addHandler(UIElement.pointerMove, _pointerMove)
        ..addHandler(UIElement.pointerDown, _pointerDown)
        ..addHandler(UIElement.pointerUp, _pointerUp)
        ..addHandler(UIElement.keyDown, _keyDown);

  /// The window of the inspector, when it stands open.
  Window? get window => _window;

  /// Whether the window of the inspector stands open.
  bool get isOpen => _window?.isOpen ?? false;

  /// Whether the inspector takes the pointer of the target window.
  bool get isPicking => _isPicking;

  /// The chosen element.
  UIElement? get selectedElement => _selected;

  /// The tree of the elements the inspector shows, when it stands open.
  TreeView<UIElement>? get tree => _tree;

  /// The panel of the properties of the chosen element, when the inspector
  /// stands open.
  PropertyPanel? get properties => _panel;

  /// Binds the hotkey of the inspector to the target window.
  void attach() {
    if (_isAttached) return;
    _isAttached = true;
    target.hotkeys.bind(hotkey, _toggleCommand);
  }

  /// Takes the hotkey of the inspector off the target window and ends the
  /// pick mode.
  void detach() {
    if (!_isAttached) return;
    _isAttached = false;
    stopPicking();
    hideHighlight();
    target.hotkeys.unbind(hotkey);
  }

  /// Opens the window of the inspector.
  ///
  /// The method builds the window the first time, shows it through the
  /// application and starts to watch the tree of the target window: the tree
  /// is built again whenever the elements of the window change.
  Future<void> open() async {
    if (isOpen) return;
    final window = _window ??= _buildWindow();
    refresh();
    _panel?.show(_selected);
    final host = application;
    if (host != null) {
      await host.show(window, parent: target);
    } else {
      // A program without an application — a test — shows the window itself.
      await window.show();
      window.updateLayout();
    }
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(refreshInterval, (_) => _refreshIfChanged());
  }

  /// Closes the window of the inspector and ends the pick mode.
  Future<void> close() async {
    stopPicking();
    hideHighlight();
    _refreshTimer?.cancel();
    _refreshTimer = null;
    final window = _window;
    _window = null;
    _tree = null;
    _status = null;
    _pickButton = null;
    _panel?.show(null);
    _panel = null;
    if (window != null && window.isOpen) window.close();
  }

  /// Opens the inspector when it is closed and closes it when it is open.
  Future<void> toggle() async {
    if (isOpen) {
      await close();
    } else {
      await open();
    }
  }

  /// How often the inspector looks at the tree of the target window.
  static const Duration refreshInterval = Duration(milliseconds: 500);

  /// Starts the pick mode.
  ///
  /// The inspector takes the pointer of the target window: the element under
  /// the pointer is marked while the pointer moves, a click chooses it and
  /// ends the mode, and the Escape key ends the mode without a choice.
  void startPicking() {
    if (_isPicking) return;
    _isPicking = true;
    for (final root in _roots) {
      root.addController(_pickController);
    }
    _updatePickButton();
  }

  /// Ends the pick mode.
  ///
  /// The chosen element stays marked when the mode ends with a choice, and
  /// the mark of the pointer goes away when the mode is cancelled.
  void stopPicking({bool keepHighlight = true}) {
    if (!_isPicking) return;
    _isPicking = false;
    for (final root in _roots) {
      root.removeController(_pickController);
    }
    _updatePickButton();
    if (!keepHighlight) hideHighlight();
  }

  /// Chooses an element and marks it in the target window.
  ///
  /// The tree opens the nodes that hold the element and chooses its node when
  /// [reveal] stands, so an element that was picked with the pointer is seen
  /// in the tree at once.
  void select(UIElement? element, {bool reveal = false}) {
    _selected = element;
    highlight(element);
    if (reveal) _revealInTree();
    _panel?.show(element);
    _updateStatus();
  }

  /// Marks an element in the target window.
  void highlight(UIElement? element) {
    final layer = target.tooltipLayer;
    if (element == null) {
      hideHighlight();
      return;
    }
    final highlight = _highlight ??= ElementHighlight();
    highlight.size = element.bounds.size;
    layer.show(
      highlight,
      ownerArea: element.bounds,
      placement: PopupPlacement.atOwner,
    );
    _highlightedBounds = element.bounds;
    target.requestFrame();
  }

  /// Takes the mark of the element away.
  void hideHighlight() {
    final highlight = _highlight;
    if (highlight == null) return;
    if (identical(target.tooltipLayer.content, highlight)) {
      target.tooltipLayer.hide();
      _highlightedBounds = null;
      target.requestFrame();
    }
  }

  /// Builds the tree of the target window again.
  ///
  /// The nodes that were open stay open, and the chosen element stays chosen
  /// when it still lives in the tree.
  void refresh() {
    final tree = _tree;
    if (tree == null) return;
    final expanded = <UIElement>{
      for (final node in _allNodes(tree.nodes))
        if (tree.isExpanded(node)) node.value,
    };
    final roots = buildElementTree(target);
    _isSyncingTree = true;
    try {
      tree.nodes = roots;
      _expand(roots, expanded);
      _selectInTree(_selected);
    } finally {
      _isSyncingTree = false;
    }
    _lastSignature = _signatureOf(target);
    _panel?.refresh();
    _updateStatus();
  }

  /// Takes the inspector off the window and closes its own window.
  void dispose() {
    detach();
    final window = _window;
    _window = null;
    _tree = null;
    _status = null;
    _pickButton = null;
    _panel?.show(null);
    _panel = null;
    _highlight?.dispose();
    _highlight = null;
    if (window != null && window.isOpen) window.close();
  }

  /// The roots of the target window that hear the pointer while the inspector
  /// picks.
  Iterable<UIElement> get _roots => [
    if (target.content != null) target.content!,
    target.overlay,
    target.tooltipLayer,
    target.dialogLayer,
  ];

  Window _buildWindow() {
    final pick = Button(
      content: Label(text: 'Pick an element'),
      onClick: () =>
          isPicking ? stopPicking(keepHighlight: false) : startPicking(),
    );
    final refreshButton = Button(
      content: Label(text: 'Refresh'),
      onClick: refresh,
    );
    final status = Label(text: '', fontSize: 12);
    final tree = TreeView<UIElement>(
      nodeTemplate: (node) =>
          Label(text: describeElement(node.value), fontSize: 13),
    )..activateOnSingleClick = true;
    tree.selectionModel.addSelectionChangedListener((model, added, removed) {
      if (_isSyncingTree) return;
      final node = tree.selectedNode;
      if (node != null) select(node.value);
    });
    _pickButton = pick;
    _status = status;
    _tree = tree;
    final panel = _panel = PropertyPanel(onChanged: _propertyChanged);
    final window = Window(
      title: 'DUI Inspector — ${target.title}',
      width: 920,
      height: 640,
      content: StackPanel(
        spacing: 8,
        padding: const EdgeInsets.all(12),
        children: [
          StackPanel(
            orientation: Orientation.horizontal,
            spacing: 8,
            children: [pick, refreshButton],
          ),
          status,
          StackPanel(
            orientation: Orientation.horizontal,
            spacing: 12,
            children: [
              ScrollViewer(content: tree)
                ..expandsHorizontally = true
                ..expandsVertically = true,
              panel.view
                ..expandsHorizontally = true
                ..expandsVertically = true,
            ],
          )..expandsVertically = true,
        ],
      ),
    )..theme = blueprintTheme(isDark: false);
    window.onCloseRequested = (closing) {
      stopPicking(keepHighlight: false);
      hideHighlight();
      _refreshTimer?.cancel();
      _refreshTimer = null;
      return true;
    };
    return window;
  }

  void _refreshIfChanged() {
    final tree = _tree;
    if (tree == null) return;
    if (_signatureOf(target) != _lastSignature) {
      refresh();
    } else {
      _panel?.refresh();
    }
    _syncHighlight();
  }

  /// Moves the mark of the chosen element when its place changed.
  ///
  /// A property that the panel wrote may change the size of the element or the
  /// place it takes, so the mark follows the element on the next look at it.
  void _syncHighlight() {
    final element = _selected;
    if (element == null || element.isDisposed || _isPicking) return;
    if (!identical(target.tooltipLayer.content, _highlight)) return;
    if (_highlightedBounds == element.bounds) return;
    highlight(element);
  }

  /// A value of the panel of the properties was written into the element.
  void _propertyChanged() {
    target.requestFrame();
    _updateStatus();
  }

  String _lastSignature = '';

  /// The signature of the tree of a window: it changes whenever an element is
  /// added to the tree or taken away from it.
  String _signatureOf(Window window) {
    final signature = StringBuffer();
    void walk(UIElement element) {
      signature.write('${identityHashCode(element)};');
      for (final child in element.logicalChildren) {
        walk(child);
      }
    }

    for (final root in _roots) {
      walk(root);
    }
    return signature.toString();
  }

  void _pointerMove(Object sender, PointerEventArgs args) {
    if (!_isPicking) return;
    final element = args.originalSource;
    if (element is UIElement) highlight(element);
    args.handled = true;
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!_isPicking) return;
    // The press belongs to the inspector: the program under it does not react.
    args.handled = true;
    if (args.button != PointerButton.primary) return;
    final element = args.originalSource;
    stopPicking();
    if (element is UIElement) select(element, reveal: true);
  }

  void _pointerUp(Object sender, PointerEventArgs args) {
    if (!_isPicking) return;
    args.handled = true;
  }

  void _keyDown(Object sender, KeyEventArgs args) {
    if (!_isPicking || args.key != 'escape') return;
    stopPicking(keepHighlight: false);
    args.handled = true;
  }

  void _updatePickButton() {
    final button = _pickButton;
    if (button == null) return;
    final content = button.content;
    if (content is Label) {
      content.text = _isPicking ? 'Stop picking' : 'Pick an element';
    }
  }

  void _updateStatus() {
    final status = _status;
    if (status == null) return;
    final element = _selected;
    if (element == null) {
      status.text = 'Nothing is chosen.';
      return;
    }
    final bounds = element.bounds;
    status.text =
        '${describeElement(element)} — '
        '${bounds.width.toStringAsFixed(1)}×'
        '${bounds.height.toStringAsFixed(1)} at '
        '(${bounds.left.toStringAsFixed(1)}, ${bounds.top.toStringAsFixed(1)})';
  }

  void _revealInTree() {
    final tree = _tree;
    final element = _selected;
    if (tree == null || element == null) return;
    final node = findElementNode(tree.nodes, element);
    if (node == null) return;
    _isSyncingTree = true;
    try {
      for (final parent in pathToNode(node)) {
        if (!identical(parent, node)) tree.expand(parent);
      }
      _selectInTree(element);
    } finally {
      _isSyncingTree = false;
    }
  }

  void _selectInTree(UIElement? element) {
    final tree = _tree;
    if (tree == null) return;
    if (element == null) {
      tree.selectionModel.clear();
      return;
    }
    final node = findElementNode(tree.nodes, element);
    if (node == null) return;
    final index = tree.visibleNodes.indexOf(node);
    if (index < 0) return;
    tree.selectionModel.select(index);
  }

  Iterable<TreeNode<UIElement>> _allNodes(
    Iterable<TreeNode<UIElement>> nodes,
  ) sync* {
    for (final node in nodes) {
      yield node;
      yield* _allNodes(node.children);
    }
  }

  void _expand(Iterable<TreeNode<UIElement>> nodes, Set<UIElement> expanded) {
    final tree = _tree;
    if (tree == null) return;
    for (final node in nodes) {
      if (expanded.contains(node.value)) tree.expand(node);
      _expand(node.children, expanded);
    }
  }
}
