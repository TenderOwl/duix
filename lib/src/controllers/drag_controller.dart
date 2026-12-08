import '../events.dart';
import '../geometry.dart';
import '../ui_element.dart';
import 'event_controller.dart';

/// The phase of a drag.
enum DragPhase { begin, update, end, cancel }

/// The arguments of a drag.
///
/// The phase of the arguments says where the drag is: it began, the pointer
/// moved, the pointer was released or the drag was cancelled.
class DragEventArgs extends RoutedEventArgs {
  DragEventArgs({
    required this.phase,
    required this.position,
    this.delta = const Point(0, 0),
    this.startPosition = const Point(0, 0),
  });

  /// The phase of the drag.
  final DragPhase phase;

  /// Where the pointer is.
  final Point position;

  /// How far the pointer went since the last report.
  final Point delta;

  /// Where the drag began.
  final Point startPosition;

  /// The whole way the pointer went since the drag began.
  Point get totalDelta =>
      Point(position.x - startPosition.x, position.y - startPosition.y);
}

/// The listener that hears the drag.
typedef DragListener = void Function(DragEventArgs args);

/// A controller of the dragging of the pointer.
///
/// The controller hears the press of the pointer on the element it is
/// attached to and follows the pointer while the button is held, even when
/// the pointer leaves the element: the controller takes the pointer, so the
/// moves and the release come to the element that holds the controller.
///
/// The drag is told through one listener, and the phase of the arguments says
/// where the drag is:
///
/// - `DragPhase.begin` — the drag began;
/// - `DragPhase.update` — the pointer moved;
/// - `DragPhase.end` — the pointer was released;
/// - `DragPhase.cancel` — the drag was cancelled.
///
/// The press belongs to the element that holds the controller: the press on a
/// child of the element does not start the drag. A disabled element does not
/// drag either.
///
/// The controller hears the press in the capture phase, so the drag begins
/// before the element takes the press for itself.
class DragController extends EventController {
  DragController({this.button = PointerButton.primary})
    : super(phase: EventPhase.capture) {
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.pointerMove, _pointerMove);
    addHandler(UIElement.pointerUp, _pointerUp);
  }

  /// The button that starts the drag.
  PointerButton button;

  final _listeners = <DragListener>[];
  EventHost? _host;
  bool _isDragging = false;
  Point _startPosition = const Point(0, 0);
  Point _lastPosition = const Point(0, 0);

  /// Whether the drag is going now.
  bool get isDragging => _isDragging;

  /// Where the drag began.
  Point get startPosition => _startPosition;

  /// Adds a listener that hears the drag.
  void addDragListener(DragListener listener) => _listeners.add(listener);

  /// Takes the listener off the drag.
  void removeDragListener(DragListener listener) => _listeners.remove(listener);

  /// Cancels the drag.
  ///
  /// The element that holds the controller says that the drag is over, for
  /// example when it leaves the tree. The drag ends and the pointer goes
  /// back to the tree.
  void cancel() {
    if (!_isDragging) return;
    _report(DragPhase.cancel, _lastPosition, const Point(0, 0));
    _stop();
  }

  @override
  void onElementUnmounted() {
    cancel();
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (_isDragging) return;
    if (args.button != button) return;
    final host = currentHost;
    if (host == null) return;
    // The press belongs to the element that holds the controller.
    if (!host.takesPressOf(args.originalSource)) return;
    if (!host.isEnabled) return;
    if (!host.capturePointer()) return;
    _isDragging = true;
    _host = host;
    _startPosition = args.position;
    _lastPosition = args.position;
    _report(DragPhase.begin, args.position, const Point(0, 0));
  }

  void _pointerMove(Object sender, PointerEventArgs args) {
    if (!_isDragging) return;
    final delta = Point(
      args.position.x - _lastPosition.x,
      args.position.y - _lastPosition.y,
    );
    _lastPosition = args.position;
    _report(DragPhase.update, args.position, delta);
  }

  void _pointerUp(Object sender, PointerEventArgs args) {
    if (!_isDragging) return;
    final delta = Point(
      args.position.x - _lastPosition.x,
      args.position.y - _lastPosition.y,
    );
    _lastPosition = args.position;
    _report(DragPhase.end, args.position, delta);
    _stop();
  }

  void _stop() {
    _isDragging = false;
    _host?.releasePointer();
    _host = null;
  }

  void _report(DragPhase phase, Point position, Point delta) {
    final args = DragEventArgs(
      phase: phase,
      position: position,
      delta: delta,
      startPosition: _startPosition,
    );
    for (final listener in List<DragListener>.of(_listeners)) {
      listener(args);
    }
  }
}
