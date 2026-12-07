import 'ui_element.dart';

/// The signals of a control that shows items.
///
/// A control with items tells about what happens with them: an item is
/// clicked, double-clicked or chosen. The signals come one after another, the
/// way a desktop toolkit tells them apart, so a program hears the ones it
/// needs and changes the behavior of the control with its own properties.
///
/// The control chooses an item by the keyboard and by a double click. A
/// program that wants another behavior sets [activateOnSingleClick] and hears
/// the click and the double click apart.
mixin ItemSignals<T> on UIElement {
  final _itemActivatedHandlers = <void Function(T item)>[];
  final _itemClickedHandlers = <void Function(T item)>[];
  final _itemDoubleClickedHandlers = <void Function(T item)>[];

  /// Whether a single click chooses the item.
  ///
  /// The property is off by default: an item is chosen by the keyboard or by
  /// a double click, the way a desktop toolkit does it.
  bool get activateOnSingleClick;
  set activateOnSingleClick(bool value);

  /// Adds a handler that runs when an item is chosen.
  void addItemActivatedHandler(void Function(T item) handler) =>
      _itemActivatedHandlers.add(handler);

  /// Removes a handler that runs when an item is chosen.
  void removeItemActivatedHandler(void Function(T item) handler) =>
      _itemActivatedHandlers.remove(handler);

  /// Adds a handler that runs when an item is clicked.
  void addItemClickedHandler(void Function(T item) handler) =>
      _itemClickedHandlers.add(handler);

  /// Removes a handler that runs when an item is clicked.
  void removeItemClickedHandler(void Function(T item) handler) =>
      _itemClickedHandlers.remove(handler);

  /// Adds a handler that runs when an item is double-clicked.
  void addItemDoubleClickedHandler(void Function(T item) handler) =>
      _itemDoubleClickedHandlers.add(handler);

  /// Removes a handler that runs when an item is double-clicked.
  void removeItemDoubleClickedHandler(void Function(T item) handler) =>
      _itemDoubleClickedHandlers.remove(handler);

  /// Tells that an item is chosen.
  void emitItemActivated(T item) {
    for (final handler in List<void Function(T item)>.of(
      _itemActivatedHandlers,
    )) {
      handler(item);
    }
  }

  /// Tells that an item is clicked.
  void emitItemClicked(T item) {
    for (final handler in List<void Function(T item)>.of(
      _itemClickedHandlers,
    )) {
      handler(item);
    }
  }

  /// Tells that an item is double-clicked.
  void emitItemDoubleClicked(T item) {
    for (final handler in List<void Function(T item)>.of(
      _itemDoubleClickedHandlers,
    )) {
      handler(item);
    }
  }

  /// Tells the signals of a press on an item.
  ///
  /// The first press of a pair tells the click and the second press tells the
  /// double click. The item is chosen by the press that completes the choice:
  /// the first one when [activateOnSingleClick] is on and the second one when
  /// it is off. A pair of clicks chooses the item once, whichever way the
  /// control is set.
  void emitItemPress(T item, int clickCount) {
    if (clickCount <= 1) {
      emitItemClicked(item);
      if (activateOnSingleClick) emitItemActivated(item);
      return;
    }
    emitItemDoubleClicked(item);
    if (!activateOnSingleClick && clickCount == 2) emitItemActivated(item);
  }

  /// Drops the handlers of the signals, so a disposed control keeps nobody.
  @override
  void onDisposed() {
    _itemActivatedHandlers.clear();
    _itemClickedHandlers.clear();
    _itemDoubleClickedHandlers.clear();
    super.onDisposed();
  }
}
