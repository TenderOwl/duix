/// What happened to the items of a model.
///
/// The event tells where the change happened and how many items were removed
/// and added there. A model that a selection follows uses the event to move
/// the selection with the items.
final class ItemsChangedEvent {
  const ItemsChangedEvent({
    required this.index,
    this.removed = 0,
    this.added = 0,
  });

  /// The place where the change happened.
  final int index;

  /// The number of the items that are gone.
  final int removed;

  /// The number of the items that are new.
  final int added;

  @override
  String toString() =>
      'ItemsChangedEvent(index: $index, removed: $removed, added: $added)';
}

/// Called when the items of a model change.
typedef ItemsChangedListener = void Function(ItemsChangedEvent event);

/// A source of items that a selection can follow.
///
/// The source tells how many items it holds and what changed, so a selection
/// moves with the items instead of staying on the numbers of the items that
/// are gone.
abstract interface class SelectionSource {
  /// The number of the items of the source.
  int get count;

  /// Adds a listener that hears about the changes of the items.
  void addItemsChangedListener(ItemsChangedListener listener);

  /// Removes a listener that hears about the changes of the items.
  void removeItemsChangedListener(ItemsChangedListener listener);
}

/// Called when the content of one item of a model changes.
typedef ItemChangedListener<T> = void Function(int index, T item);

/// Called when an item is put into a model.
typedef ItemInsertedListener<T> = void Function(int index, T item);

/// Called when an item is taken out of a model.
typedef ItemRemovedListener<T> = void Function(int index, T item);

/// A model of a list of items.
///
/// The model owns the items and tells about their changes: an item is added,
/// put in, replaced, taken out or its content changes. A model is the data of
/// a list: the view reads the items from the model and redraws itself when
/// they change.
final class ListModel<T> implements SelectionSource {
  ListModel([Iterable<T> items = const []]) : _items = List<T>.of(items);

  final List<T> _items;
  final _changedListeners = <ItemsChangedListener>[];
  final _itemChangedListeners = <ItemChangedListener<T>>[];
  final _itemInsertedListeners = <ItemInsertedListener<T>>[];
  final _itemRemovedListeners = <ItemRemovedListener<T>>[];

  @override
  int get count => _items.length;

  /// The item at the index.
  T itemAt(int index) {
    RangeError.checkValidIndex(index, _items, 'index', _items.length);
    return _items[index];
  }

  /// The items of the model.
  ///
  /// The list is a copy, so the program cannot change the model through it.
  List<T> get items => List<T>.unmodifiable(_items);

  /// Adds the item to the end of the model.
  void add(T item) {
    _items.add(item);
    _notifyInserted(_items.length - 1, item);
    _notify(ItemsChangedEvent(index: _items.length - 1, added: 1));
  }

  /// Puts the item at the index.
  void insert(int index, T item) {
    RangeError.checkValidIndex(index, _items, 'index', _items.length + 1);
    _items.insert(index, item);
    _notifyInserted(index, item);
    _notify(ItemsChangedEvent(index: index, added: 1));
  }

  /// Takes the item at the index out of the model.
  T removeAt(int index) {
    final item = _items.removeAt(index);
    _notifyRemoved(index, item);
    _notify(ItemsChangedEvent(index: index, removed: 1));
    return item;
  }

  /// Puts another item at the index.
  void replace(int index, T item) {
    RangeError.checkValidIndex(index, _items, 'index', _items.length);
    final old = _items[index];
    _items[index] = item;
    _notifyRemoved(index, old);
    _notifyInserted(index, item);
    _notify(ItemsChangedEvent(index: index, removed: 1, added: 1));
  }

  /// Takes every item out of the model.
  void clear() {
    if (_items.isEmpty) return;
    final removed = _items.length;
    for (var index = removed - 1; index >= 0; index--) {
      _notifyRemoved(index, _items[index]);
    }
    _items.clear();
    _notify(ItemsChangedEvent(index: 0, removed: removed));
  }

  /// Tells that the content of the item at the index changed.
  ///
  /// The item stays in the model, so the selection does not move, but a view
  /// that shows the item redraws it.
  void notifyItemChanged(int index) {
    RangeError.checkValidIndex(index, _items, 'index', _items.length);
    final item = _items[index];
    for (final listener in List<ItemChangedListener<T>>.of(
      _itemChangedListeners,
    )) {
      listener(index, item);
    }
  }

  @override
  void addItemsChangedListener(ItemsChangedListener listener) {
    _changedListeners.add(listener);
  }

  @override
  void removeItemsChangedListener(ItemsChangedListener listener) {
    _changedListeners.remove(listener);
  }

  /// Adds a listener that hears about the changes of the content of the
  /// items.
  void addItemChangedListener(ItemChangedListener<T> listener) {
    _itemChangedListeners.add(listener);
  }

  /// Removes a listener that hears about the changes of the content of the
  /// items.
  void removeItemChangedListener(ItemChangedListener<T> listener) {
    _itemChangedListeners.remove(listener);
  }

  /// Adds a handler that runs when an item is put into the model.
  ///
  /// The handler hears about every item that comes into the model, so a
  /// program can follow the model without looking at the change of the whole
  /// list.
  void addItemInsertedHandler(ItemInsertedListener<T> handler) {
    _itemInsertedListeners.add(handler);
  }

  /// Removes a handler that runs when an item is put into the model.
  void removeItemInsertedHandler(ItemInsertedListener<T> handler) {
    _itemInsertedListeners.remove(handler);
  }

  /// Adds a handler that runs when an item is taken out of the model.
  void addItemRemovedHandler(ItemRemovedListener<T> handler) {
    _itemRemovedListeners.add(handler);
  }

  /// Removes a handler that runs when an item is taken out of the model.
  void removeItemRemovedHandler(ItemRemovedListener<T> handler) {
    _itemRemovedListeners.remove(handler);
  }

  void _notifyInserted(int index, T item) {
    for (final handler in List<ItemInsertedListener<T>>.of(
      _itemInsertedListeners,
    )) {
      handler(index, item);
    }
  }

  void _notifyRemoved(int index, T item) {
    for (final handler in List<ItemRemovedListener<T>>.of(
      _itemRemovedListeners,
    )) {
      handler(index, item);
    }
  }

  void _notify(ItemsChangedEvent event) {
    for (final listener in List<ItemsChangedListener>.of(_changedListeners)) {
      listener(event);
    }
  }
}
