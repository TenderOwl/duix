import '../events.dart';
import '../geometry.dart';
import '../ui_element.dart';
import 'event_controller.dart';

/// The state of a gesture.
enum GestureState { none, claimed, denied }

/// The phase of a gesture.
enum GesturePhase { begin, update, end, cancel }

/// The arguments of a gesture.
///
/// The phase of the arguments says where the gesture is: it took the sequence
/// of the pointer, the pointer went, the sequence ended, or the gesture did
/// not get the sequence.
class GestureEventArgs extends RoutedEventArgs {
  GestureEventArgs({
    required this.phase,
    required this.position,
    this.delta = const Point(0, 0),
    this.startPosition = const Point(0, 0),
    this.pressCount = 1,
  });

  /// The phase of the gesture.
  final GesturePhase phase;

  /// Where the pointer is.
  final Point position;

  /// How far the pointer went since the last report.
  final Point delta;

  /// Where the gesture began.
  final Point startPosition;

  /// How many clicks in a row the pointer made at this place.
  final int pressCount;

  /// The whole way the pointer went since the gesture began.
  Point get totalDelta =>
      Point(position.x - startPosition.x, position.y - startPosition.y);
}

/// The listener that hears the gesture.
typedef GestureListener = void Function(GestureEventArgs args);

/// A group of gestures.
///
/// The gestures of one group compete for the pointer: the gesture that
/// recognizes its shape first takes the sequence of the pointer, and the
/// other gestures of the group are denied it.
class GestureGroup {
  final _gestures = <GestureController>[];

  /// The gesture that holds the sequence of the pointer now.
  GestureController? get claimedGesture => _claimed;
  GestureController? _claimed;

  /// The gestures of the group.
  Iterable<GestureController> get gestures =>
      List<GestureController>.unmodifiable(_gestures);

  /// Adds the gesture to the group.
  void addGesture(GestureController gesture) {
    if (_gestures.contains(gesture)) return;
    _gestures.add(gesture);
  }

  /// Takes the gesture off the group.
  void removeGesture(GestureController gesture) {
    _gestures.remove(gesture);
    if (identical(_claimed, gesture)) _claimed = null;
  }

  /// The group gives the sequence of the pointer to the gesture.
  ///
  /// The sequence goes to the first gesture that asks for it. The other
  /// gestures of the group that watch the pointer are denied it.
  bool claim(GestureController gesture) {
    if (_claimed != null && !identical(_claimed, gesture)) return false;
    _claimed = gesture;
    for (final other in List<GestureController>.of(_gestures)) {
      if (identical(other, gesture)) continue;
      other.deny();
    }
    return true;
  }

  /// The sequence of the pointer is over.
  void release(GestureController gesture) {
    if (identical(_claimed, gesture)) _claimed = null;
  }
}

/// The base of the gestures.
///
/// A gesture watches the pointer and recognizes a shape: a click, a drag, a
/// swipe. The gesture that recognizes its shape first takes the sequence of
/// the pointer, and the other gestures of its group are denied it.
///
/// The gesture says about itself through one listener, and the phase of the
/// arguments says where the gesture is:
///
/// - `GesturePhase.begin` — the gesture took the sequence of the pointer;
/// - `GesturePhase.update` — the pointer went;
/// - `GesturePhase.end` — the sequence ended and the gesture is over;
/// - `GesturePhase.cancel` — the gesture did not get the sequence: another
///   gesture of the group took it, or the pointer was released before the
///   gesture recognized its shape.
///
/// The press belongs to the element that holds the gesture: the press on a
/// child of the element does not start the gesture. The gesture watches the
/// pointer while it is over the element, so a gesture that has to recognize
/// its shape outside of the element needs the pointer: the gesture takes it
/// as soon as it takes the sequence.
abstract class GestureController extends EventController {
  GestureController({GestureGroup? group, this.button = PointerButton.primary})
    : super(phase: EventPhase.capture) {
    this.group = group;
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.pointerMove, _pointerMove);
    addHandler(UIElement.pointerUp, _pointerUp);
  }

  /// The button that starts the gesture.
  final PointerButton button;

  GestureGroup? _group;

  /// The group of the gesture.
  ///
  /// The gestures of one group compete for the pointer. A gesture without a
  /// group competes with nobody and always gets the sequence.
  GestureGroup? get group => _group;
  set group(GestureGroup? value) {
    if (identical(_group, value)) return;
    _group?.removeGesture(this);
    _group = value;
    _group?.addGesture(this);
  }

  GestureState _state = GestureState.none;

  /// The state of the gesture.
  GestureState get state => _state;

  final _listeners = <GestureListener>[];

  /// Adds a listener that hears the gesture.
  void addGestureListener(GestureListener listener) => _listeners.add(listener);

  /// Takes the listener off the gesture.
  void removeGestureListener(GestureListener listener) =>
      _listeners.remove(listener);

  bool _isWatching = false;
  EventHost? _host;
  Point _startPosition = const Point(0, 0);
  Point _lastPosition = const Point(0, 0);
  int _pressCount = 1;

  /// Where the gesture began.
  Point get startPosition => _startPosition;

  /// How many clicks in a row the pointer made at this place.
  int get pressCount => _pressCount;

  /// Whether the gesture recognizes its shape while the pointer goes.
  ///
  /// The gesture takes the sequence of the pointer as soon as the shape is
  /// recognized.
  bool recognizeMove(Point position) => false;

  /// Whether the gesture recognizes its shape when the pointer is released.
  bool recognizeRelease(Point position) => false;

  /// The gesture calls the method when the pointer is pressed on the element.
  ///
  /// A gesture that measures the time of the press starts its watch here.
  void onPressed(PointerEventArgs args) {}

  /// The gesture is denied the sequence of the pointer.
  ///
  /// Another gesture of the group took the sequence, so the gesture stops
  /// watching the pointer.
  void deny() {
    if (!_isWatching) return;
    _isWatching = false;
    _state = GestureState.denied;
    _report(GesturePhase.cancel, _lastPosition, const Point(0, 0));
    _finish();
  }

  @override
  void onElementUnmounted() {
    if (!_isWatching) return;
    _report(GesturePhase.cancel, _lastPosition, const Point(0, 0));
    _finish();
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (_isWatching) {
      // The pointer was released somewhere else, so the sequence ended
      // without the gesture.
      _report(GesturePhase.cancel, _lastPosition, const Point(0, 0));
      _finish();
    }
    _state = GestureState.none;
    if (args.button != button) return;
    final host = currentHost;
    if (host == null) return;
    // The press belongs to the element that holds the gesture.
    if (!host.takesPressOf(args.originalSource)) return;
    if (!host.isEnabled) return;
    _isWatching = true;
    _host = host;
    _startPosition = args.position;
    _lastPosition = args.position;
    _pressCount = args.clickCount;
    onPressed(args);
  }

  void _pointerMove(Object sender, PointerEventArgs args) {
    if (!_isWatching) return;
    if (_state == GestureState.claimed) {
      final delta = Point(
        args.position.x - _lastPosition.x,
        args.position.y - _lastPosition.y,
      );
      _lastPosition = args.position;
      _report(GesturePhase.update, args.position, delta);
      return;
    }
    if (!recognizeMove(args.position)) return;
    _lastPosition = args.position;
    _claim(args.position);
  }

  void _pointerUp(Object sender, PointerEventArgs args) {
    if (!_isWatching) return;
    final delta = Point(
      args.position.x - _lastPosition.x,
      args.position.y - _lastPosition.y,
    );
    _lastPosition = args.position;
    if (_state == GestureState.claimed) {
      _report(GesturePhase.end, args.position, delta);
      _finish();
      return;
    }
    if (recognizeRelease(args.position) && _claim(args.position)) {
      _report(GesturePhase.end, args.position, delta);
      _finish();
      return;
    }
    // The pointer was released before the gesture recognized its shape.
    _report(GesturePhase.cancel, args.position, delta);
    _finish();
  }

  /// The gesture takes the sequence of the pointer.
  bool _claim(Point position) {
    final group = _group;
    if (group != null && !group.claim(this)) {
      // Another gesture of the group holds the sequence.
      _isWatching = false;
      _state = GestureState.denied;
      _report(GesturePhase.cancel, position, const Point(0, 0));
      _finish();
      return false;
    }
    _state = GestureState.claimed;
    _host?.capturePointer();
    _report(GesturePhase.begin, position, const Point(0, 0));
    return true;
  }

  void _finish() {
    _isWatching = false;
    _host?.releasePointer();
    _host = null;
    _group?.release(this);
  }

  void _report(GesturePhase phase, Point position, Point delta) {
    final args = GestureEventArgs(
      phase: phase,
      position: position,
      delta: delta,
      startPosition: _startPosition,
      pressCount: _pressCount,
    );
    for (final listener in List<GestureListener>.of(_listeners)) {
      listener(args);
    }
  }
}
