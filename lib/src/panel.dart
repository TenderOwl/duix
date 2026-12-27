import 'dart:collection';

import 'ui_element.dart';

abstract class Panel extends UIElement {
  late final ElementChildrenList children = ElementChildrenList._(this);

  /// Called when the list of the children changes.
  ///
  /// A panel that keeps something beside its children — the borders of a
  /// splitter, for example — hears about the change here and keeps its own
  /// parts in step with the list.
  void onChildrenChanged() {}

  @override
  Iterable<UIElement> get logicalChildren => children;

  @override
  void removeChild(UIElement child) {
    final index = children.indexOf(child);
    if (index >= 0) children.removeAt(index);
  }
}

final class ElementChildrenList extends ListBase<UIElement> {
  ElementChildrenList._(this.owner);

  final Panel owner;
  final _items = <UIElement>[];

  @override
  int get length => _items.length;

  @override
  set length(int newLength) {
    if (newLength < 0) throw RangeError.value(newLength, 'newLength');
    if (newLength < _items.length) {
      while (_items.length > newLength) {
        removeAt(_items.length - 1);
      }
      return;
    }
    if (newLength == _items.length) return;
    throw UnsupportedError(
      'Add elements explicitly instead of extending length.',
    );
  }

  @override
  UIElement operator [](int index) => _items[index];

  @override
  void operator []=(int index, UIElement value) {
    final oldValue = _items[index];
    if (identical(oldValue, value)) return;
    _prepareChild(value);
    _items[index] = value;
    oldValue.attachToParent(null);
    oldValue.mountTo(null);
    owner.invalidateMeasure();
    owner.onChildrenChanged();
  }

  @override
  void add(UIElement element) {
    _prepareChild(element);
    _items.add(element);
    owner.invalidateMeasure();
    owner.onChildrenChanged();
  }

  @override
  void insert(int index, UIElement element) {
    if (index < 0 || index > _items.length) {
      throw RangeError.range(index, 0, _items.length, 'index');
    }
    _prepareChild(element);
    _items.insert(index, element);
    owner.invalidateMeasure();
    owner.onChildrenChanged();
  }

  /// Moves [element] to [index] without taking it out of the tree.
  ///
  /// The index counts the places of the list the element leaves behind, so
  /// the last index puts the element at the end. The element keeps its
  /// parent and stays mounted, so it keeps the focus, the caret and the
  /// scroll offset it holds.
  void moveTo(int index, UIElement element) {
    final from = _items.indexOf(element);
    if (from < 0) {
      throw ArgumentError.value(
        element,
        'element',
        'The element is not a child of this panel.',
      );
    }
    if (index < 0 || index > _items.length - 1) {
      throw RangeError.range(index, 0, _items.length - 1, 'index');
    }
    _items.removeAt(from);
    _items.insert(index, element);
    owner.invalidateMeasure();
    owner.onChildrenChanged();
  }

  @override
  UIElement removeAt(int index) {
    final element = _items.removeAt(index);
    element.attachToParent(null);
    element.mountTo(null);
    owner.invalidateMeasure();
    owner.onChildrenChanged();
    return element;
  }

  /// Takes an element out of the list.
  ///
  /// The list of the children is a list of elements that belong to the panel,
  /// so the element that leaves the list has to leave the panel with it. The
  /// list of the library moves the last element of the list into the place of
  /// the element that leaves, and that element still belongs to the panel, so
  /// the move is refused. The element is taken out by its place instead.
  @override
  bool remove(Object? element) {
    if (element is! UIElement) return false;
    final index = _items.indexOf(element);
    if (index < 0) return false;
    removeAt(index);
    return true;
  }

  @override
  void clear() {
    for (final element in _items) {
      element.attachToParent(null);
      element.mountTo(null);
    }
    _items.clear();
    owner.invalidateMeasure();
    owner.onChildrenChanged();
  }

  void _prepareChild(UIElement element) {
    if (element.isDisposed) {
      throw StateError('A disposed element cannot be added to the tree.');
    }
    if (element.logicalParent != null) {
      throw StateError('The element already belongs to another parent.');
    }
    element.attachToParent(owner);
    element.mountTo(owner.window);
  }
}
