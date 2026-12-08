import 'geometry.dart';

/// How an event walks the tree of the elements.
///
/// A direct event goes to the element alone, so the parents of the element do
/// not see it. A tunnel goes from the root of the tree down to the element, so
/// the parents see the event before the element does. A bubble goes from the
/// element up to the root of the tree, so the parents see the event after the
/// element does.
enum RoutingStrategy { direct, bubble, tunnel }

/// The phase of the propagation of an event.
///
/// The event comes down the tree in the capture phase, comes to the target in
/// the target phase, and goes up the tree in the bubble phase.
enum EventPhase { capture, target, bubble }

/// The element that a controller listens through.
///
/// The tree tells the controller the element that is speaking, so a controller
/// that needs the element knows where it works. The controller of a drag takes
/// the pointer through the element.
abstract interface class EventHost {
  /// Whether the element takes the input.
  bool get isEnabled;

  /// Takes the pointer, so the moves and the release come to the element.
  bool capturePointer();

  /// Gives the pointer back.
  void releasePointer();
}

/// A controller of the events of the tree.
///
/// The controller is a separate object: the same controller can be attached to
/// several elements and taken off them, so the behavior of the controller is
/// written once and used where it is needed. The controller says in which
/// phase of the propagation it wants to hear the event:
///
/// - `EventPhase.capture` — the event comes down the tree, from the root of
///   the tree to the target, so the controller hears the event before the
///   target does;
/// - `EventPhase.target` — the event comes to the target alone, so the
///   controller hears the event of the element it is attached to and of
///   nothing else;
/// - `EventPhase.bubble` — the event goes up the tree, from the target to the
///   root of the tree, so the controller hears the event after the target
///   does.
///
/// The controller subscribes to the events it wants to hear. A handler that
/// took the event (`args.handled = true`) stops the propagation, so the
/// elements that come after do not see the event.
///
/// The handlers of an element hear the events before the controllers of the
/// element, and the controllers hear the events in the order they were
/// attached.
class EventController {
  EventController({this.phase = EventPhase.target});

  /// The phase of the propagation in which the controller hears the events.
  EventPhase phase;

  /// The phase of the propagation in which the controller hears [event].
  ///
  /// The controller hears every event in [phase]. A controller that hears
  /// different events in different phases overrides this method: the
  /// controller of the movement of the pointer hears the entry and the exit of
  /// the pointer in the phase of the target, and the movement of the pointer
  /// in the phase of the capture.
  EventPhase phaseOf(RoutedEvent<dynamic> event) => phase;

  final _handlers = <RoutedEvent<dynamic>, List<Object>>{};
  EventHost? _currentHost;

  /// The element that the controller hears the event through.
  ///
  /// The tree sets the element while the controller handles the event, so a
  /// controller that needs the element (the controller of a drag takes the
  /// pointer) knows where it works. The element is null outside of an event.
  EventHost? get currentHost => _currentHost;

  /// Subscribes the controller to the event.
  void addHandler<T extends RoutedEventArgs>(
    RoutedEvent<T> event,
    RoutedEventHandler<T> handler,
  ) {
    _handlers.putIfAbsent(event, () => <Object>[]).add(handler);
  }

  /// Takes the subscription of the controller off the event.
  void removeHandler<T extends RoutedEventArgs>(
    RoutedEvent<T> event,
    RoutedEventHandler<T> handler,
  ) {
    _handlers[event]?.remove(handler);
  }

  /// The tree calls the method when the element that holds the controller
  /// leaves the tree.
  ///
  /// A controller of a gesture ends the gesture and gives the pointer back
  /// here.
  void onElementUnmounted() {}

  /// Gives the event to the handlers of the controller.
  ///
  /// The tree calls the method when the event comes to the phase of the
  /// controller, and tells the controller the element that is speaking. The
  /// controller takes the event when a handler of the controller took it.
  bool handleEvent<T extends RoutedEventArgs>(
    RoutedEvent<T> event,
    T args,
    EventHost host,
  ) {
    final previous = _currentHost;
    _currentHost = host;
    try {
      final handlers = _handlers[event];
      if (handlers == null) return false;
      for (final handler in List<Object>.of(handlers)) {
        (handler as RoutedEventHandler<T>)(this, args);
        if (args.handled) return true;
      }
      return false;
    } finally {
      _currentHost = previous;
    }
  }
}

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
