import 'events.dart';
import 'geometry.dart';
import 'menu.dart';
import 'popup.dart';
import 'ui_element.dart';

/// A menu that the popup layer of a window shows.
///
/// The popup menu holds a menu and shows it in the popup layer of the window
/// of the owner: under the owner or at the point of the pointer. The menu
/// closes when an item is chosen, when the pointer clicks outside of it or
/// when the Escape key closes the popup.
final class PopupMenu {
  PopupMenu({Menu? menu}) : _menu = menu ?? Menu();

  final Menu _menu;
  PopupLayer? _overlay;
  bool _isOpen = false;

  /// The menu that the popup shows.
  Menu get menu => _menu;

  /// Whether the menu is open.
  bool get isOpen => _isOpen;

  /// Shows the menu under the owner.
  ///
  /// The menu opens in the popup layer of the window of the owner, under the
  /// area of the owner or under the owner itself.
  void showUnder(
    UIElement owner, {
    Rect? area,
    PopupPlacement placement = PopupPlacement.below,
  }) {
    final overlay = owner.window?.overlay;
    if (overlay == null) return;
    _open(
      overlay,
      ownerArea: area ?? owner.bounds,
      placement: placement,
    );
  }

  /// Shows the menu at the point of the pointer.
  void showAt(UIElement owner, Point position) {
    final overlay = owner.window?.overlay;
    if (overlay == null) return;
    _open(
      overlay,
      ownerArea: Rect.fromLTWH(position.x, position.y, 0, 0),
      placement: PopupPlacement.atPointer,
      pointerPosition: position,
    );
  }

  /// Closes the menu.
  void close() {
    if (!_isOpen) return;
    _isOpen = false;
    final overlay = _overlay;
    _overlay = null;
    overlay?.removeClosedListener(_closed);
    _menu.removeClosedHandler(_menuClosed);
    overlay?.close();
  }

  void _open(
    PopupLayer overlay, {
    required Rect ownerArea,
    required PopupPlacement placement,
    Point? pointerPosition,
  }) {
    close();
    _overlay = overlay;
    _isOpen = true;
    overlay.addClosedListener(_closed);
    _menu.addClosedHandler(_menuClosed);
    // The menu opens without an item that stands out, so the keyboard starts
    // at the first item of the menu.
    _menu.highlight(null);
    overlay.open(
      _menu,
      ownerArea: ownerArea,
      pointerPosition: pointerPosition,
      placement: placement,
    );
    // The menu keeps the focus, so the keyboard walks through its items.
    _menu.focus();
  }

  /// The popup layer closed the menu itself.
  void _closed() {
    if (!_isOpen) return;
    _isOpen = false;
    _overlay?.removeClosedListener(_closed);
    _menu.removeClosedHandler(_menuClosed);
  }

  /// The menu closed itself.
  void _menuClosed() {
    close();
  }
}

/// A menu that the secondary button of the pointer opens.
///
/// The context menu belongs to an element: the element takes the menu, and
/// the secondary button of the pointer opens it at the place of the pointer.
final class ContextMenu {
  ContextMenu({Menu? menu}) : _popup = PopupMenu(menu: menu);

  final PopupMenu _popup;
  UIElement? _owner;

  /// The menu that the context menu opens.
  Menu get menu => _popup.menu;

  /// Whether the menu is open.
  bool get isOpen => _popup.isOpen;

  /// The element the menu belongs to.
  UIElement? get owner => _owner;

  /// Takes the menu to an element.
  ///
  /// The secondary button of the pointer over the element opens the menu at
  /// the place of the pointer.
  void attachTo(UIElement owner) {
    detach();
    _owner = owner;
    owner.addHandler(UIElement.pointerDown, _pointerDown);
  }

  /// Gives the menu back.
  void detach() {
    final owner = _owner;
    _owner = null;
    owner?.removeHandler(UIElement.pointerDown, _pointerDown);
  }

  /// Opens the menu at the point.
  void showAt(Point position) {
    final owner = _owner;
    if (owner == null) return;
    _popup.showAt(owner, position);
  }

  /// Closes the menu.
  void close() => _popup.close();

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (args.button != PointerButton.secondary) return;
    final owner = _owner;
    if (owner == null) return;
    _popup.showAt(owner, args.position);
    args.handled = true;
  }
}
