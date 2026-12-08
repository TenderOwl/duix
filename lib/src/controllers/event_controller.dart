import '../events.dart';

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

  /// Whether the press of the source belongs to the element.
  ///
  /// The press belongs to the element itself. It belongs to the element as
  /// well when the source is a child of the element and the element takes the
  /// press of its children.
  bool takesPressOf(Object? source);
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
