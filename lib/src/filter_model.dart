import 'list_model.dart';

/// The rule that tells whether an item is visible.
typedef ItemFilter<T> = bool Function(T item);

/// Called when an item of the source becomes visible or hidden.
typedef VisibilityChangedListener<T> = void Function(T item, bool visible);

/// A model that shows the items of another model that pass a filter.
///
/// The filter model is the model of a view: it holds the visible items and
/// tells where every one of them stands in the model it wraps. A selection
/// that follows the filter model works with the numbers of the visible items,
/// and the filter model translates them back to the numbers of the items of
/// the source.
final class FilterModel<T> implements SelectionSource {
  FilterModel(this.source, {ItemFilter<T>? filter}) : _filter = filter {
    _rebuild();
    source.addItemsChangedListener(_sourceChanged);
  }

  /// The model the filter takes the items from.
  final ListModel<T> source;

  ItemFilter<T>? _filter;
  final _visible = <int>[];
  final _visibleBySource = <int, int>{};
  final _changedListeners = <ItemsChangedListener>[];
  final _visibilityListeners = <VisibilityChangedListener<T>>[];

  /// The rule that tells whether an item is visible.
  ///
  /// Without a rule every item of the source is visible.
  ItemFilter<T>? get filter => _filter;
  set filter(ItemFilter<T>? value) {
    if (_filter == value) return;
    _filter = value;
    final before = List<int>.of(_visible);
    _rebuild();
    _notifyDifference(before, _visible);
    _notifyVisibility(before.toSet(), _visible.toSet());
  }

  @override
  int get count => _visible.length;

  /// The visible item at the index.
  T itemAt(int index) {
    RangeError.checkValidIndex(index, _visible, 'index', _visible.length);
    return source.itemAt(_visible[index]);
  }

  /// The number of the item in the source model.
  int sourceIndexOf(int index) {
    RangeError.checkValidIndex(index, _visible, 'index', _visible.length);
    return _visible[index];
  }

  /// The number of the visible item of the item of the source model, -1 when
  /// the item is not visible.
  int filteredIndexOf(int sourceIndex) => _visibleBySource[sourceIndex] ?? -1;

  /// Whether the item of the source model is visible.
  bool isVisible(int sourceIndex) => _visibleBySource.containsKey(sourceIndex);

  /// The visible items.
  List<T> get items => List<T>.unmodifiable([
    for (final index in _visible) source.itemAt(index),
  ]);

  @override
  void addItemsChangedListener(ItemsChangedListener listener) {
    _changedListeners.add(listener);
  }

  @override
  void removeItemsChangedListener(ItemsChangedListener listener) {
    _changedListeners.remove(listener);
  }

  /// Adds a handler that runs when an item becomes visible or hidden.
  ///
  /// The handler hears about every item that the filter takes in or lets go,
  /// so a program can follow the visible items one by one.
  void addVisibilityChangedHandler(VisibilityChangedListener<T> handler) {
    _visibilityListeners.add(handler);
  }

  /// Removes a handler that runs when an item becomes visible or hidden.
  void removeVisibilityChangedHandler(VisibilityChangedListener<T> handler) {
    _visibilityListeners.remove(handler);
  }

  /// Whether the item passes the filter.
  bool accepts(T item) {
    final filter = _filter;
    if (filter == null) return true;
    return filter(item);
  }

  void _rebuild() {
    _visible.clear();
    for (var index = 0; index < source.count; index++) {
      if (accepts(source.itemAt(index))) _visible.add(index);
    }
    _rebuildReverse();
  }

  void _rebuildReverse() {
    _visibleBySource.clear();
    for (var index = 0; index < _visible.length; index++) {
      _visibleBySource[_visible[index]] = index;
    }
  }

  /// Moves the visible items with the items of the source.
  ///
  /// The change of the source comes in the numbers of the source, so the
  /// visible items are counted again and the event is told in the numbers of
  /// the visible items.
  void _sourceChanged(ItemsChangedEvent event) {
    if (event.removed == 0 && event.added == 0) return;
    final before = List<int>.of(_visible);

    // The visible items that stand before the change stay where they are.
    var visibleBefore = 0;
    while (visibleBefore < before.length &&
        before[visibleBefore] < event.index) {
      visibleBefore++;
    }
    // The visible items that are gone stand right after them.
    var removedVisible = 0;
    while (visibleBefore + removedVisible < before.length &&
        before[visibleBefore + removedVisible] < event.index + event.removed) {
      removedVisible++;
    }

    final next = <int>[];
    for (var index = 0; index < visibleBefore; index++) {
      next.add(before[index]);
    }
    var addedVisible = 0;
    for (var index = event.index; index < event.index + event.added; index++) {
      if (accepts(source.itemAt(index))) {
        next.add(index);
        addedVisible++;
      }
    }
    final shift = event.added - event.removed;
    for (
      var index = visibleBefore + removedVisible;
      index < before.length;
      index++
    ) {
      next.add(before[index] + shift);
    }

    _visible
      ..clear()
      ..addAll(next);
    _rebuildReverse();
    _notify(
      ItemsChangedEvent(
        index: visibleBefore,
        removed: removedVisible,
        added: addedVisible,
      ),
    );
  }

  /// Tells what changed between two sets of the visible items.
  ///
  /// The items that stayed visible keep their places, so the change is told
  /// as the part that was removed and the part that was added.
  void _notifyDifference(List<int> before, List<int> next) {
    var start = 0;
    while (start < before.length &&
        start < next.length &&
        before[start] == next[start]) {
      start++;
    }
    var lastBefore = before.length - 1;
    var lastNext = next.length - 1;
    while (lastBefore >= start &&
        lastNext >= start &&
        before[lastBefore] == next[lastNext]) {
      lastBefore--;
      lastNext--;
    }
    _notify(
      ItemsChangedEvent(
        index: start,
        removed: lastBefore - start + 1,
        added: lastNext - start + 1,
      ),
    );
  }

  /// Tells which items became visible and which became hidden.
  ///
  /// The change of the filter moves the items between the two sets, so the
  /// items that changed are told one by one.
  void _notifyVisibility(Set<int> before, Set<int> after) {
    final changed = <int>{};
    for (final index in before) {
      if (!after.contains(index)) changed.add(index);
    }
    for (final index in after) {
      if (!before.contains(index)) changed.add(index);
    }
    if (changed.isEmpty) return;
    final ordered = changed.toList()..sort();
    for (final index in ordered) {
      final item = source.itemAt(index);
      final visible = after.contains(index);
      for (final handler in List<VisibilityChangedListener<T>>.of(
        _visibilityListeners,
      )) {
        handler(item, visible);
      }
    }
  }

  void _notify(ItemsChangedEvent event) {
    if (event.removed == 0 && event.added == 0) return;
    for (final listener in List<ItemsChangedListener>.of(_changedListeners)) {
      listener(event);
    }
  }
}
