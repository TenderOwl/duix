import 'dart:collection';
import 'dart:math' as math;

import 'command.dart';
import 'control_look.dart';
import 'controllers/event_controller.dart';
import 'drawing.dart';
import 'ellipsize.dart';
import 'events.dart';
import 'geometry.dart';
import 'header_bar.dart';
import 'hotkey.dart';
import 'menu.dart';
import 'observable.dart';
import 'popup_menu.dart';
import 'properties.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'templated_control.dart';
import 'text_layout.dart';
import 'text_rendering.dart';
import 'ui_element.dart';

/// A title of a menu bar with the menu that it opens.
///
/// The title shows the name of its menu and opens it under itself. The menu
/// stands in the popup layer of the window, so it covers the content of the
/// window and closes when a click falls outside of it.
///
/// The title can hold a hotkey: the combination of keys that opens the menu.
/// The hotkey of the title works in the window of the bar, while the commands
/// of the items of the menu work in every window of the program, when the
/// program binds them in the registry of the application.
final class MenuBarItem extends TemplatedControl with TextRendering {
  MenuBarItem({
    String text = '',
    Menu? menu,
    Hotkey? hotkey,
    double fontSize = 14,
  }) : _menu = menu ?? Menu() {
    addPropertyListener(_propertyChanged);
    setValue(textProperty, text);
    setValue(fontSizeProperty, fontSize);
    if (hotkey != null) setValue(hotkeyProperty, hotkey);
  }

  /// The text of a title that rests.
  static const defaultText = '';

  /// The size of the font of a title that rests.
  static const defaultFontSize = 14.0;

  /// The color of the text of a title that rests.
  static const defaultColor = StateValue.constant(Color(0xFF000000));

  /// The color of the background of the title that stands out.
  static const defaultHighlightColor = StateValue.constant(Color(0x18000000));

  /// The room at the start and at the end of a title.
  static const double itemPadding = 8;

  /// The room above and below the text of a title.
  static const double itemPaddingVertical = 4;

  /// The least height of a title.
  static const double titleHeight = 24;

  /// The text of the title.
  static const textProperty = DuiProperty<MenuBarItem, String>(
    name: 'text',
    defaultValue: defaultText,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the font of the text of the title.
  static const fontSizeProperty = DuiProperty<MenuBarItem, double>(
    name: 'fontSize',
    defaultValue: defaultFontSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the text of the title.
  ///
  /// The value holds the color of the text in every state of the title, so a
  /// theme can tell how the text looks under the pointer.
  static const colorProperty = DuiProperty<MenuBarItem, StateValue<Color>>(
    name: 'color',
    defaultValue: defaultColor,
    affectsPaint: true,
  );

  /// The color of the background of the title that stands out.
  ///
  /// The value holds the color of the background in every state of the title.
  static const highlightColorProperty =
      DuiProperty<MenuBarItem, StateValue<Color>>(
        name: 'highlightColor',
        defaultValue: defaultHighlightColor,
        affectsPaint: true,
      );

  /// The radius of the corners of the plate of a title that stands out.
  ///
  /// A title that stands out shows a plate, and the radius makes the plate a
  /// rounded one. A radius of zero keeps the plate a rectangle.
  static const highlightCornerRadiusProperty = DuiProperty<MenuBarItem, double>(
    name: 'highlightCornerRadius',
    defaultValue: 0.0,
    affectsPaint: true,
  );

  /// The room around the plate of a title that stands out.
  ///
  /// The room is measured from the edges of the strip that holds the bar of
  /// the menus, so the plate of a title keeps its place in the strip whatever
  /// the height of the title is.
  static const highlightInsetProperty = DuiProperty<MenuBarItem, EdgeInsets>(
    name: 'highlightInset',
    defaultValue: EdgeInsets.zero,
    affectsPaint: true,
  );

  /// The room between the strip that holds the bar and the menu of a title.
  ///
  /// The menu of a title opens under the strip that holds the bar, and the
  /// room keeps the menu from touching the plate of the title.
  static const popupGapProperty = DuiProperty<MenuBarItem, double>(
    name: 'popupGap',
    defaultValue: 0.0,
    affectsPaint: true,
  );

  /// The hotkey that opens the menu of the title.
  ///
  /// The hotkey belongs to the window of the bar: the title binds it in the
  /// registry of the hotkeys of the window while it lives in it.
  static const hotkeyProperty = DuiProperty<MenuBarItem, Hotkey?>(
    name: 'hotkey',
    defaultValue: null,
    affectsPaint: true,
  );

  final Menu _menu;
  late final PopupMenu _popup = PopupMenu(menu: _menu);
  late final Command _openCommand = CallbackCommand(onExecute: _open);
  WindowHost? _host;
  HotkeyRegistry? _registry;
  Hotkey? _boundHotkey;
  bool _isOpen = false;

  /// The menu of the title.
  ///
  /// The menu opens in the popup layer of the window of the title, under the
  /// title itself.
  Menu get menu => _menu;

  /// Whether the menu of the title is open.
  bool get isOpen => _isOpen;

  /// The text of the title.
  String get text => getValue<String>(textProperty);
  set text(String value) => setValue(textProperty, value);

  /// The size of the font of the text of the title.
  double get fontSize => getValue<double>(fontSizeProperty);
  set fontSize(double value) => setValue(fontSizeProperty, value);

  /// The color of the text of the title.
  StateValue<Color> get color => getValue<StateValue<Color>>(colorProperty);
  set color(StateValue<Color> value) => setValue(colorProperty, value);

  /// The color of the text of the title that fits the state of the title right
  /// now.
  Color get resolvedColor =>
      color.resolve(state) ??
      defaultColor.resolve(state) ??
      const Color(0xFF000000);

  /// The color of the background of the title that stands out.
  StateValue<Color> get highlightColor =>
      getValue<StateValue<Color>>(highlightColorProperty);
  set highlightColor(StateValue<Color> value) =>
      setValue(highlightColorProperty, value);

  /// The radius of the corners of the plate of a title that stands out.
  double get highlightCornerRadius =>
      getValue<double>(highlightCornerRadiusProperty);
  set highlightCornerRadius(double value) =>
      setValue(highlightCornerRadiusProperty, value);

  /// The room around the plate of a title that stands out.
  EdgeInsets get highlightInset => getValue<EdgeInsets>(highlightInsetProperty);
  set highlightInset(EdgeInsets value) =>
      setValue(highlightInsetProperty, value);

  /// The room between the strip that holds the bar and the menu of a title.
  double get popupGap => getValue<double>(popupGapProperty);
  set popupGap(double value) => setValue(popupGapProperty, value);

  /// The color of the background of the title that fits the state of the title
  /// right now.
  Color get resolvedHighlightColor =>
      highlightColor.resolve(state) ??
      defaultHighlightColor.resolve(state) ??
      const Color(0x18000000);

  /// The hotkey that opens the menu of the title.
  Hotkey? get hotkey => getValue<Hotkey?>(hotkeyProperty);
  set hotkey(Hotkey? value) => setValue(hotkeyProperty, value);

  /// Opens the menu of the title under it.
  ///
  /// The method does nothing when the title cannot be used, when it lives in
  /// no window or when its menu stands open already.
  void openMenu() {
    if (!isEnabled) return;
    if (_isOpen) return;
    if (window == null) return;
    _popup.showUnder(this, area: _popupArea);
    _setOpen(true);
  }

  /// The area the menu of the title opens for.
  ///
  /// The menu opens under the strip that holds the bar of the menus, and the
  /// room of [popupGap] keeps it from touching the plate of the title. A bar
  /// that stands in no strip opens its menu under its own titles.
  Rect get _popupArea {
    final strip = _strip;
    final bottom = strip?.bounds.bottom ?? bounds.bottom;
    return Rect.fromLTWH(bounds.left, bottom, bounds.width, popupGap);
  }

  /// Closes the menu of the title.
  void closeMenu() {
    if (!_isOpen) return;
    _setOpen(false);
    _popup.close();
  }

  /// The title opens the menu of the bar.
  void _open() => openMenu();

  /// The title stands out while its menu is open.
  void _setOpen(bool value) {
    if (_isOpen == value) return;
    _isOpen = value;
    invalidatePaint();
    if (value) return;
    // The bar knows which menu stands open, so it forgets this one.
    final parent = logicalParent;
    if (parent is MenuBar) parent._menuClosed(this);
  }

  /// The title heard about a change of a property of it.
  void _propertyChanged(PropertyChangedEvent event) {
    if (identical(event.property, hotkeyProperty)) {
      _bindHotkey();
    }
  }

  @override
  void onMounted() {
    super.onMounted();
    final host = window;
    _host = host;
    host?.overlay.addClosedListener(_overlayClosed);
    _bindHotkey();
  }

  @override
  void onUnmounted() {
    _unbindHotkey();
    _host?.overlay.removeClosedListener(_overlayClosed);
    _host = null;
    _setOpen(false);
    _popup.close();
    releaseTextLayout();
    super.onUnmounted();
  }

  @override
  void onDisposed() => releaseTextLayout();

  /// The popup layer closed the menu of the title.
  ///
  /// The menu closes by itself when an item of it is chosen, when the pointer
  /// clicks outside of it or when the Escape key closes the popup.
  void _overlayClosed() {
    if (!_isOpen) return;
    _setOpen(false);
  }

  /// Binds the hotkey of the title in the registry of the window.
  void _bindHotkey() {
    final hotkey = this.hotkey;
    final registry = _host?.hotkeys;
    if (hotkey == null || registry == null) {
      _unbindHotkey();
      return;
    }
    if (identical(_boundHotkey, hotkey) && identical(_registry, registry)) {
      return;
    }
    _unbindHotkey();
    registry.bind(hotkey, _openCommand);
    _registry = registry;
    _boundHotkey = hotkey;
  }

  /// Takes the hotkey of the title off the registry of the window.
  void _unbindHotkey() {
    final registry = _registry;
    final hotkey = _boundHotkey;
    _registry = null;
    _boundHotkey = null;
    if (registry == null || hotkey == null) return;
    // The program may have bound the hotkey to its own command while the title
    // lived in the window, so the binding goes only when it is still ours.
    if (!identical(registry.commandFor(hotkey), _openCommand)) return;
    registry.unbind(hotkey);
  }

  @override
  bool get isFocusable => false;

  @override
  String get semanticsName => text;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.menuItem;

  @override
  Size measureContentCore(Size availableSize) {
    final layout = _textLayout(double.infinity);
    final width = layout.width + itemPadding * 2;
    final height = math.max(
      layout.height + itemPaddingVertical * 2,
      titleHeight,
    );
    return Size(width, height);
  }

  @override
  void arrangeContentCore(Rect finalRect) {}

  @override
  void renderContentCore(DrawingContext context) {
    if (isOpen || isPointerOver) {
      final color = resolvedHighlightColor;
      if (color.alpha != 0) {
        final rect = _highlightRect;
        final radius = highlightCornerRadius;
        final paint = Paint(color);
        if (radius > 0) {
          context.drawRoundedRect(rect, radius, radius, paint);
        } else {
          context.drawRect(rect, paint);
        }
      }
    }
    final layout = _textLayout(math.max(0, bounds.width - itemPadding * 2));
    if (layout.width <= 0) return;
    // The text of a title never leaves the title: the text that does not fit
    // is cut by the edge of it.
    drawTextInside(
      context,
      layout,
      position: Point(
        bounds.left + itemPadding,
        bounds.top + (bounds.height - layout.height) / 2,
      ),
      paint: Paint(resolvedColor),
    );
  }

  /// The place of the plate of the title.
  ///
  /// The plate stands against the edges of the strip that holds the bar of
  /// the menus, and the room of [highlightInset] keeps it away from them.
  /// A bar that stands in no strip keeps the place of its own titles.
  Rect get _highlightRect {
    final inset = highlightInset;
    final strip = _strip;
    final top = strip?.bounds.top ?? bounds.top;
    final bottom = strip?.bounds.bottom ?? bounds.bottom;
    return Rect.fromLTWH(
      bounds.left + inset.left,
      top + inset.top,
      math.max(0, bounds.width - inset.left - inset.right),
      math.max(0, bottom - top - inset.top - inset.bottom),
    );
  }

  /// The strip that holds the bar of the menus.
  ///
  /// The plate of a title and the menu of a title stand against the edges of
  /// the strip, so the strip tells the title where they stand.
  HeaderBar? get _strip {
    var parent = logicalParent;
    while (parent != null) {
      if (parent is HeaderBar) return parent;
      parent = parent.logicalParent;
    }
    return null;
  }

  /// The layout of the text of the title.
  ///
  /// The title of a menu is one line, so the text that does not fit the room
  /// of the title is cut with an ellipsis in place of the part it lost.
  TextLayout _textLayout(double width) => textLayout(
    text: text,
    fontSize: fontSize,
    maxWidth: width,
    ellipsize: Ellipsize.end,
  );
}

/// The bar of the menus of a program.
///
/// The bar holds the titles of the menus. A press on a title opens its menu
/// under the title, in the popup layer of the window, and the menu closes when
/// an item of it is chosen or when the pointer clicks outside of it. Only one
/// menu of the bar stands open at a time: a press on another title opens that
/// menu and closes the one that stood open.
///
/// The bar lives in a window, so the commands of the items of its menus can
/// be bound in the registry of the hotkeys of the window or in the registry of
/// the hotkeys of the application. The registry of the window wins, so the
/// hotkey of a window replaces the hotkey of the program.
final class MenuBar extends TemplatedControl with ControlLookMixin<MenuBar> {
  MenuBar({Iterable<MenuBarItem> items = const []}) {
    // The bar is a strip at the top of its place, so it keeps its own height
    // and does not stretch to the height of the window.
    verticalAlignment = VerticalAlignment.top;
    for (final item in items) {
      add(item);
    }
  }

  /// The look of the panel of the bar.
  static const lookProperty = DuiProperty<MenuBar, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: StateValue.constant(ControlLook()),
    affectsPaint: true,
  );

  @override
  DuiProperty<MenuBar, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;

  /// The color of the background of the bar.
  static const defaultBackground = Color(0xFFF6F5F4);

  /// The background of the bar.
  static const backgroundProperty = DuiProperty<MenuBar, Color>(
    name: 'background',
    defaultValue: defaultBackground,
    affectsPaint: true,
  );

  late final _items = _MenuBarItems(this);
  late final _controller = _MenuBarController(this);
  WindowHost? _host;
  UIElement? _root;
  MenuBarItem? _openItem;

  /// The background of the bar.
  Color get background => getValue(backgroundProperty);
  set background(Color value) => setValue(backgroundProperty, value);

  /// The titles of the menus of the bar.
  List<MenuBarItem> get items => _items;

  /// The title whose menu stands open, if there is one.
  MenuBarItem? get openItem => _openItem;

  /// Adds a title to the end of the bar.
  void add(MenuBarItem item) => _items.add(item);

  /// Puts a title into the bar at the given place.
  void insert(int index, MenuBarItem item) => _items.insert(index, item);

  /// Takes a title out of the bar.
  void remove(MenuBarItem item) => _items.remove(item);

  /// Takes the title at the given place out of the bar.
  void removeAt(int index) => _items.removeAt(index);

  /// Takes every title out of the bar.
  void clear() => _items.clear();

  /// The title under the position, if there is one.
  MenuBarItem? itemAt(Point position) {
    for (final item in _items) {
      if (item.bounds.contains(position)) return item;
    }
    return null;
  }

  /// Opens the menu of the title under it.
  ///
  /// The menu that stood open closes, so only one menu of the bar stands open
  /// at a time. A press on the title of the menu that stands open closes it.
  void openMenu(MenuBarItem item) {
    if (!isEnabled || !item.isEnabled) return;
    final open = _openItem;
    if (identical(open, item)) {
      closeMenu();
      return;
    }
    open?.closeMenu();
    _openItem = item;
    item.openMenu();
  }

  /// Closes the menu that stands open.
  void closeMenu() {
    final open = _openItem;
    _openItem = null;
    open?.closeMenu();
  }

  /// The menu of the title closed itself.
  void _menuClosed(MenuBarItem item) {
    if (!identical(_openItem, item)) return;
    _openItem = null;
  }

  @override
  void onMounted() {
    super.onMounted();
    final host = window;
    _host = host;
    // The controller hears the press of the pointer before the target of it
    // does, so the press on a title opens its menu even when the popup layer
    // of the window stands over the bar.
    _root = host?.rootElement;
    _root?.addController(_controller);
    host?.overlay.addController(_controller);
  }

  @override
  void onUnmounted() {
    _root?.removeController(_controller);
    _root = null;
    _host?.overlay.removeController(_controller);
    _host = null;
    closeMenu();
    super.onUnmounted();
  }

  @override
  Iterable<UIElement> get logicalChildren => _items;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.group;

  @override
  SemanticsState get semanticsState => SemanticsState(disabled: !isEnabled);

  @override
  void removeChild(UIElement child) {
    for (final item in List<MenuBarItem>.of(_items)) {
      if (identical(item, child)) {
        _items.remove(item);
        return;
      }
    }
  }

  @override
  Size measureContentCore(Size availableSize) {
    var width = 0.0;
    var height = 0.0;
    for (final item in _items) {
      final size = item.measure(const Size(double.infinity, double.infinity));
      width += size.width;
      height = math.max(height, size.height);
    }
    return Size(width, height);
  }

  @override
  void arrangeContentCore(Rect finalRect) {
    var left = finalRect.left;
    for (final item in _items) {
      final size = item.desiredSize;
      final room = finalRect.right - left;
      // A bar that has no room for a title gives it none, and the title that
      // does not fit takes the room that is left of the others.
      final width = room <= 0 ? 0.0 : (size.width <= room ? size.width : room);
      item.arrange(Rect.fromLTWH(left, finalRect.top, width, finalRect.height));
      left += width;
    }
  }

  @override
  void renderContentCore(DrawingContext context) {
    context.drawRect(bounds, Paint(background));
    for (final item in _items) {
      item.render(context);
    }
  }
}

/// The controller that opens the menu of the bar under the pointer.
///
/// The controller hears the press before the target of it does, so the press
/// on a title opens its menu even when the menu of another title stands open:
/// the popup layer of the window takes every click outside of the popup, and
/// the title would never see the press.
final class _MenuBarController extends EventController {
  _MenuBarController(this._bar) : super(phase: EventPhase.capture) {
    addHandler(UIElement.previewPointerDown, _previewPointerDown);
  }

  final MenuBar _bar;

  void _previewPointerDown(Object sender, PointerEventArgs args) {
    if (args.button != PointerButton.primary) return;
    final item = _bar.itemAt(args.position);
    if (item == null) return;
    _bar.openMenu(item);
    // The press belongs to the bar, so the content under the menu stays quiet.
    args.handled = true;
  }
}

/// The titles of a menu bar.
///
/// The list keeps the titles of the bar in the tree of the window: a title
/// that is added to the bar is mounted with it, and a title that is taken out
/// leaves the window.
final class _MenuBarItems extends ListBase<MenuBarItem> {
  _MenuBarItems(this.owner);

  final MenuBar owner;
  final _items = <MenuBarItem>[];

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
      'Add titles explicitly instead of extending length.',
    );
  }

  @override
  MenuBarItem operator [](int index) => _items[index];

  @override
  void operator []=(int index, MenuBarItem value) {
    final old = _items[index];
    if (identical(old, value)) return;
    _prepare(value);
    _items[index] = value;
    old
      ..attachToParent(null)
      ..mountTo(null);
    owner.invalidateMeasure();
  }

  @override
  void add(MenuBarItem element) {
    _prepare(element);
    _items.add(element);
    owner.invalidateMeasure();
  }

  @override
  void insert(int index, MenuBarItem element) {
    _prepare(element);
    _items.insert(index, element);
    owner.invalidateMeasure();
  }

  @override
  MenuBarItem removeAt(int index) {
    final element = _items.removeAt(index);
    element
      ..attachToParent(null)
      ..mountTo(null);
    owner.invalidateMeasure();
    return element;
  }

  @override
  void clear() {
    for (final element in _items) {
      element
        ..attachToParent(null)
        ..mountTo(null);
    }
    _items.clear();
    owner.invalidateMeasure();
  }

  void _prepare(MenuBarItem element) {
    if (element.isDisposed) {
      throw StateError('A disposed title cannot be added to the bar.');
    }
    if (element.logicalParent != null) {
      throw StateError('The title already belongs to another parent.');
    }
    element
      ..attachToParent(owner)
      ..mountTo(owner.window);
  }
}
