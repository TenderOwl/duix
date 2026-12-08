import '../events.dart';
import '../geometry.dart';
import '../ui_element.dart';
import 'event_controller.dart';

/// The phase of the movement of the pointer.
enum MotionPhase { enter, leave, motion }

/// The arguments of the movement of the pointer.
///
/// The phase of the arguments says where the pointer is: it came over the
/// element, it left the element, or it went.
class MotionEventArgs extends RoutedEventArgs {
  MotionEventArgs({
    required this.phase,
    required this.position,
    this.delta = const Point(0, 0),
  });

  /// The phase of the movement.
  final MotionPhase phase;

  /// Where the pointer is.
  final Point position;

  /// How far the pointer went since the last report.
  final Point delta;
}

/// The listener that hears the movement of the pointer.
typedef MotionListener = void Function(MotionEventArgs args);

/// A controller of the movement of the pointer.
///
/// The controller tells when the pointer comes over the element it is
/// attached to and when it leaves it, and how the pointer goes while it is
/// over the element. The controller hears the pointer over the children of
/// the element as well, so a container knows where the pointer is inside it.
///
/// The pointer comes and goes to the element alone, so the entry and the exit
/// of the pointer come in the phase of the target. The movement of the
/// pointer comes to the whole way of the pointer, so the controller hears it
/// in the phase of the capture. The phase of the controller does not change
/// that: the controller refuses another phase.
class MotionController extends EventController {
  MotionController() {
    addHandler(UIElement.pointerEnter, _enter);
    addHandler(UIElement.pointerLeave, _leave);
    addHandler(UIElement.pointerMove, _motion);
  }

  final _listeners = <MotionListener>[];
  Point _lastPosition = const Point(0, 0);
  bool _isPointerOver = false;

  /// Whether the pointer is over the element now.
  bool get isPointerOver => _isPointerOver;

  @override
  set phase(EventPhase value) {
    throw UnsupportedError(
      'The controller of the movement of the pointer hears the entry and the '
      'exit of the pointer in the phase of the target and the movement of the '
      'pointer in the phase of the capture.',
    );
  }

  @override
  EventPhase phaseOf(RoutedEvent<dynamic> event) {
    if (event == UIElement.pointerMove) return EventPhase.capture;
    return EventPhase.target;
  }

  /// Adds a listener that hears the movement of the pointer.
  void addMotionListener(MotionListener listener) => _listeners.add(listener);

  /// Takes the listener off the movement of the pointer.
  void removeMotionListener(MotionListener listener) =>
      _listeners.remove(listener);

  void _enter(Object sender, PointerEventArgs args) {
    _isPointerOver = true;
    _lastPosition = args.position;
    _report(MotionPhase.enter, args.position, const Point(0, 0));
  }

  void _leave(Object sender, PointerEventArgs args) {
    _isPointerOver = false;
    _report(MotionPhase.leave, args.position, const Point(0, 0));
  }

  void _motion(Object sender, PointerEventArgs args) {
    final delta = Point(
      args.position.x - _lastPosition.x,
      args.position.y - _lastPosition.y,
    );
    _lastPosition = args.position;
    _report(MotionPhase.motion, args.position, delta);
  }

  void _report(MotionPhase phase, Point position, Point delta) {
    final args = MotionEventArgs(
      phase: phase,
      position: position,
      delta: delta,
    );
    for (final listener in List<MotionListener>.of(_listeners)) {
      listener(args);
    }
  }
}
