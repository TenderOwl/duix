import 'geometry.dart';

/// How an event walks the tree of the elements.
///
/// A direct event goes to the element alone, so the parents of the element do
/// not see it. A tunnel goes from the root of the tree down to the element, so
/// the parents see the event before the element does. A bubble goes from the
/// element up to the root of the tree, so the parents see the event after the
/// element does.
enum RoutingStrategy { direct, bubble, tunnel }

final class RoutedEvent<T extends RoutedEventArgs> {
  const RoutedEvent(this.name, this.strategy);

  final String name;
  final RoutingStrategy strategy;
}

abstract class RoutedEventArgs {
  Object? originalSource;
  Object? source;
  bool handled = false;
}

typedef RoutedEventHandler<T extends RoutedEventArgs> =
    void Function(Object sender, T args);

final class PointerEventArgs extends RoutedEventArgs {
  PointerEventArgs({
    required this.pointerId,
    required this.position,
    this.button = PointerButton.primary,
    this.clickCount = 1,
    this.shiftPressed = false,
    this.controlPressed = false,
    this.metaPressed = false,
    this.altPressed = false,
  });

  final int pointerId;
  final Point position;
  final PointerButton button;

  /// How many clicks in a row the pointer made at this place.
  ///
  /// The first click of a pair counts as one and the second as two, so a
  /// control can tell a double click from a single click. The count grows
  /// while the clicks keep coming at the same place.
  final int clickCount;

  /// Whether the Shift key was held down.
  final bool shiftPressed;

  /// Whether the Control key was held down.
  final bool controlPressed;

  /// Whether the Meta key was held down.
  ///
  /// The Meta key is the Command key of Mac OS X and the Windows key.
  final bool metaPressed;

  /// Whether the Alt key was held down.
  ///
  /// The Alt key is the Option key of Mac OS X.
  final bool altPressed;

  /// Whether the primary shortcut was held down.
  ///
  /// The primary shortcut is Control on most systems and Command on Mac OS X.
  bool get primaryShortcutPressed => controlPressed || metaPressed;
}

enum PointerButton { primary, secondary, middle }

final class MouseWheelEventArgs extends RoutedEventArgs {
  MouseWheelEventArgs({
    required this.position,
    required this.deltaX,
    required this.deltaY,
  });

  final Point position;
  final double deltaX;
  final double deltaY;
}

final class KeyEventArgs extends RoutedEventArgs {
  KeyEventArgs(
    this.key, {
    this.shiftPressed = false,
    this.controlPressed = false,
    this.metaPressed = false,
    this.altPressed = false,
    this.physicalKeyCode = 0,
    this.logicalKeyCode = 0,
  });

  final String key;

  /// Backend scancode identifying the physical key position.
  final int physicalKeyCode;

  /// Backend keycode after applying the active keyboard layout.
  final int logicalKeyCode;
  final bool shiftPressed;
  final bool controlPressed;
  final bool metaPressed;

  /// Whether the Alt key is down.
  ///
  /// The Alt key is the Option key of Mac OS X.
  final bool altPressed;

  bool get primaryShortcutPressed => controlPressed || metaPressed;
}

final class TextInputEventArgs extends RoutedEventArgs {
  TextInputEventArgs(this.text);

  final String text;
}

final class TextEditingEventArgs extends RoutedEventArgs {
  TextEditingEventArgs(
    this.text, {
    this.compositionStart = -1,
    this.compositionLength = -1,
  });

  final String text;
  final int compositionStart;
  final int compositionLength;
}
