import 'dart:math' as math;

import 'controllers/drag_controller.dart';
import 'drawing.dart';
import 'geometry.dart';
import 'panel.dart';
import 'split_handle.dart';
import 'ui_element.dart';

/// A container that divides its room between several panes with borders that
/// can be dragged.
///
/// The splitter follows `GtkPaned` of GTK and the splitter of a grid of WPF:
/// the panes stand in a row or in a column, and a border stands between every
/// two of them. The border can be dragged, so the pane before it grows and the
/// pane after it shrinks.
///
/// The panes share the room of the splitter, so a window that changes its size
/// keeps the proportions of the panes. Every pane has a share of the room, and
/// the size of a pane is its share times the room.
final class Splitter extends Panel {
  Splitter({
    Orientation orientation = Orientation.horizontal,
    double handleSize = SplitHandle.defaultWidth,
    double minPaneSize = defaultMinPaneSize,
    Iterable<UIElement> children = const [],
  }) : _orientation = orientation,
       _handleSize = handleSize,
       _minPaneSize = minPaneSize {
    this.children.addAll(children);
  }

  /// The smallest size of a pane.
  static const double defaultMinPaneSize = 40;

  /// The color of the line of the borders.
  static const Color defaultHandleColor = Color(0x1F000000);

  Orientation _orientation;
  double _handleSize;
  double _minPaneSize;

  /// The share of the room that every pane takes.
  ///
  /// A share that is not known yet is null: the pane takes the size it asks
  /// for until the splitter knows the room.
  final List<double?> _shares = [];

  /// The size that every pane asks for along the main axis.
  final List<double> _naturals = [];

  final List<SplitHandle> _handles = [];
  final List<void Function(Splitter splitter, int index)> _resizeHandlers = [];

  /// The room that the panes share.
  double _room = 0;

  /// The shares of the panes at the moment the drag began.
  List<double>? _dragShares;

  /// The direction of the panes.
  ///
  /// A horizontal splitter stands the panes side by side, a vertical one
  /// stands them one above another.
  Orientation get orientation => _orientation;
  set orientation(Orientation value) {
    if (_orientation == value) return;
    _orientation = value;
    for (final handle in _handles) {
      handle.orientation = _handleOrientation;
    }
    invalidateMeasure();
  }

  /// The room that the border takes.
  double get handleSize => _handleSize;
  set handleSize(double value) {
    if (_handleSize == value) return;
    _handleSize = value;
    invalidateMeasure();
  }

  /// The smallest size of a pane.
  ///
  /// A pane that is dragged below this size stops at it, so a pane never
  /// disappears under the pointer.
  double get minPaneSize => _minPaneSize;
  set minPaneSize(double value) {
    if (_minPaneSize == value) return;
    _minPaneSize = value;
    invalidateArrange();
  }

  /// The color of the line of the borders.
  Color handleColor = defaultHandleColor;

  /// The size of the pane at [index] along the main axis.
  ///
  /// The size is the room that the pane has right now: a window that changes
  /// its size changes the sizes of the panes with it.
  double paneSize(int index) {
    _checkIndex(index);
    final share = _shares[index];
    final total = _totalShare();
    if (share == null || total <= 0 || _room <= 0) return 0;
    return share / total * _room;
  }

  /// Sets the size of the pane at [index] along the main axis.
  ///
  /// The other panes keep their proportions and take the room that the pane
  /// gives back or give the room that it takes.
  void setPaneSize(int index, double value) {
    _checkIndex(index);
    final room = _room;
    final total = _totalShare();
    if (room <= 0 || total <= 0) return;
    final least = _leastShare(total, room);
    var wanted = value / room * total;
    if (wanted < least) wanted = least;
    final rest = total - wanted;
    final restBefore = total - (_shares[index] ?? 0);
    _shares[index] = wanted;
    if (restBefore > 0 && rest > 0) {
      final factor = rest / restBefore;
      for (var i = 0; i < _shares.length; i++) {
        if (i == index) continue;
        final share = _shares[i];
        if (share == null) continue;
        _shares[i] = math.max(least, share * factor).toDouble();
      }
    }
    invalidateArrange();
    _resized(index);
  }

  /// Adds a handler that runs when a pane takes another size.
  void addPaneResizedHandler(
    void Function(Splitter splitter, int index) handler,
  ) => _resizeHandlers.add(handler);

  /// Removes a handler that runs when a pane takes another size.
  void removePaneResizedHandler(
    void Function(Splitter splitter, int index) handler,
  ) => _resizeHandlers.remove(handler);

  @override
  Iterable<UIElement> get logicalChildren => [...children, ..._handles];

  @override
  void onChildrenChanged() {
    _syncHandles();
    invalidateMeasure();
  }

  @override
  Size measureCore(Size availableSize) {
    final horizontal = _orientation == Orientation.horizontal;
    final count = children.length;
    if (count == 0) return Size.zero;
    final crossRoom = horizontal ? availableSize.height : availableSize.width;

    _naturals.clear();
    var main = 0.0;
    var cross = 0.0;
    for (final child in children) {
      final size = child.measure(
        horizontal
            ? Size(double.infinity, crossRoom)
            : Size(crossRoom, double.infinity),
      );
      _naturals.add(horizontal ? size.width : size.height);
      main += horizontal ? size.width : size.height;
      final childCross = horizontal ? size.height : size.width;
      if (childCross > cross) cross = childCross;
    }
    main += (count - 1) * _handleSize;
    return horizontal ? Size(main, cross) : Size(cross, main);
  }

  @override
  void arrangeCore(Rect finalRect) {
    final horizontal = _orientation == Orientation.horizontal;
    final count = children.length;
    if (count == 0) return;
    final mainRoom = horizontal ? finalRect.width : finalRect.height;
    final crossRoom = horizontal ? finalRect.height : finalRect.width;
    final room = math.max(0, mainRoom - (count - 1) * _handleSize).toDouble();
    _room = room;
    _settleShares();

    final sizes = _sizesOf(room);
    // A horizontal splitter runs from right to left in a tree with the right
    // to left direction, so the first pane stands at the right edge.
    final reversed = horizontal && isRightToLeft;
    var offset = reversed
        ? finalRect.right
        : (horizontal ? finalRect.left : finalRect.top);
    for (var index = 0; index < count; index++) {
      final size = sizes[index];
      if (reversed) {
        children[index].arrange(
          Rect.fromLTWH(offset - size, finalRect.top, size, crossRoom),
        );
      } else if (horizontal) {
        children[index].arrange(
          Rect.fromLTWH(offset, finalRect.top, size, crossRoom),
        );
      } else {
        children[index].arrange(
          Rect.fromLTWH(finalRect.left, offset, crossRoom, size),
        );
      }
      offset += reversed ? -size : size;
      if (index >= _handles.length) continue;
      if (reversed) {
        _handles[index].arrange(
          Rect.fromLTWH(
            offset - _handleSize,
            finalRect.top,
            _handleSize,
            crossRoom,
          ),
        );
      } else if (horizontal) {
        _handles[index].arrange(
          Rect.fromLTWH(offset, finalRect.top, _handleSize, crossRoom),
        );
      } else {
        _handles[index].arrange(
          Rect.fromLTWH(finalRect.left, offset, crossRoom, _handleSize),
        );
      }
      offset += reversed ? -_handleSize : _handleSize;
    }
  }

  @override
  void renderCore(DrawingContext context) {
    for (final child in children) {
      child.render(context);
    }
    for (final handle in _handles) {
      handle.color = handleColor;
      handle.render(context);
    }
  }

  @override
  UIElement? hitTestCore(Point position) {
    // The borders stand above the panes that they divide.
    for (final handle in _handles) {
      final hit = handle.hitTest(position);
      if (hit != null) return hit;
    }
    for (final child in children.toList().reversed) {
      final hit = child.hitTest(position);
      if (hit != null) return hit;
    }
    return null;
  }

  /// The direction of the line of the borders.
  ///
  /// The panes of a horizontal splitter stand side by side, so the border
  /// between them stands up.
  Orientation get _handleOrientation => _orientation == Orientation.horizontal
      ? Orientation.vertical
      : Orientation.horizontal;

  /// Keeps the borders in step with the panes.
  void _syncHandles() {
    final needed = children.isEmpty ? 0 : children.length - 1;
    while (_handles.length > needed) {
      final handle = _handles.removeLast();
      handle.attachToParent(null);
      handle.mountTo(null);
      handle.dispose();
    }
    while (_handles.length < needed) {
      final index = _handles.length;
      final handle = SplitHandle(
        orientation: _handleOrientation,
        onDragged: (args) => _dragged(index, args),
      )..attachToParent(this);
      _handles.add(handle);
    }
    for (final handle in _handles) {
      handle.orientation = _handleOrientation;
    }
  }

  /// Gives every pane that does not know its share yet one.
  void _settleShares() {
    while (_shares.length < children.length) {
      _shares.add(null);
    }
    while (_shares.length > children.length) {
      _shares.removeLast();
    }
    for (var index = 0; index < _shares.length; index++) {
      if (_shares[index] != null) continue;
      final natural = index < _naturals.length ? _naturals[index] : 0;
      _shares[index] = math.max(natural, _minPaneSize).toDouble();
    }
  }

  /// The size of every pane for the room of the splitter.
  List<double> _sizesOf(double room) {
    final total = _totalShare();
    if (total <= 0 || room <= 0) {
      return List<double>.filled(children.length, 0);
    }
    return [for (final share in _shares) (share ?? 0) / total * room];
  }

  /// The sum of the shares of the panes.
  double _totalShare() {
    var total = 0.0;
    for (final share in _shares) {
      total += share ?? 0;
    }
    return total;
  }

  /// The smallest share that a pane may have.
  double _leastShare(double total, double room) =>
      room <= 0 ? 0 : _minPaneSize / room * total;

  void _checkIndex(int index) {
    if (index < 0 || index >= children.length) {
      throw RangeError.range(index, 0, children.length, 'index');
    }
  }

  /// Moves the border between the panes with the pointer.
  void _dragged(int index, DragEventArgs args) {
    final room = _room;
    final total = _totalShare();
    if (room <= 0 || total <= 0) return;
    if (args.phase == DragPhase.begin) {
      _dragShares = [for (final share in _shares) share ?? 0];
      return;
    }
    if (args.phase == DragPhase.end || args.phase == DragPhase.cancel) {
      _dragShares = null;
      return;
    }
    final start = _dragShares;
    if (start == null) return;
    final least = _leastShare(total, room);
    var change = _mainDelta(args.totalDelta) / room * total;
    final before = start[index];
    final after = start[index + 1];
    if (before + change < least) change = least - before;
    if (after - change < least) change = after - least;
    _shares[index] = before + change;
    _shares[index + 1] = after - change;
    invalidateArrange();
    _resized(index);
  }

  /// How far the pointer went along the main axis.
  ///
  /// A horizontal splitter in a tree with the right to left direction runs
  /// from the other side, so the way of the pointer is the other way too.
  double _mainDelta(Point delta) {
    final horizontal = _orientation == Orientation.horizontal;
    final raw = horizontal ? delta.x : delta.y;
    if (horizontal && isRightToLeft) return -raw;
    return raw;
  }

  /// Tells the program that a pane took another size.
  void _resized(int index) {
    for (final handler in List.of(_resizeHandlers)) {
      handler(this, index);
    }
  }
}
