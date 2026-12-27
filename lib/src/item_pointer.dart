import 'controllers/click_gesture.dart';
import 'controllers/gesture.dart';
import 'controllers/motion_controller.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'item_signals.dart';
import 'items_control.dart';
import 'selection_model.dart';
import 'state_value.dart';

/// The pointer of a control that shows a list of items.
///
/// The mixin answers the pointer for the control: the press chooses the row
/// under the pointer, the release tells about the item of that row, and the
/// row under the pointer stands out while the pointer is over the control.
///
/// The click belongs to the control, so the press on a row belongs to the
/// control even when the row holds a text of its own. The press of a row that
/// answers the press itself — a button in a row — belongs to that row, and the
/// control does not choose it.
mixin ItemPointer<T> on ItemsControl<T>, ItemSignals<T> {
  /// The color of the background of the row under the pointer.
  static const defaultHoverColor = StateValue.constant(Color(0x14000000));

  /// The model of the chosen items.
  SelectionModel get selectionModel;

  /// The item at the index of the control.
  T? itemAt(int index);

  /// The color of the background of the row under the pointer.
  ///
  /// The value holds the color in every state of the control, so a theme can
  /// tell how the row under the pointer looks. The control holds the property
  /// of the color, so a theme writes it through the style of the type of the
  /// control.
  StateValue<Color> get hoverColor;
  set hoverColor(StateValue<Color> value);

  /// The color of the background of the row under the pointer that fits the
  /// state of the control right now.
  Color get resolvedHoverColor =>
      hoverColor.resolve(state) ??
      defaultHoverColor.resolve(state) ??
      const Color(0x14000000);

  /// The index of the row under the pointer.
  ///
  /// The index is null when the pointer is not over a row of the control. The
  /// index is found by the place of the pointer, so it stays right when the
  /// items of the control change under the pointer.
  int? get hoverIndex {
    final position = _pointerPosition;
    if (position == null) return null;
    return indexAt(position);
  }

  /// The place of the pointer over the control.
  Point? _pointerPosition;

  /// The control takes the press of its children.
  ///
  /// The click belongs to the control, so the press on a row of the control
  /// belongs to the control even when the row holds a text of its own.
  @override
  bool get takesPressOfChildren => true;

  /// The control handles the press of the pointer itself.
  ///
  /// The control chooses the row under the pointer, so the press belongs to
  /// the control and not to the container of it.
  @override
  bool get handlesPointerPress => true;

  /// The index of the row the pointer was pressed on.
  int? _pressedIndex;

  /// Whether the press belongs to the row it was pressed on.
  bool _pressBelongsToRow = false;

  /// Starts the pointer of the control.
  ///
  /// The control calls the method in its constructor: the gesture of the click
  /// and the controller of the movement of the pointer belong to the control.
  void initItemPointer() {
    final click = _ItemClickGesture(onItemPressed: _pressed);
    click.addGestureListener(_clicked);
    addController(click);
    final motion = MotionController();
    motion.addMotionListener(_pointerMoved);
    addController(motion);
  }

  /// The control answers the press on the row.
  ///
  /// The method returns whether the press belongs to the row: the control
  /// chooses the row, and the release of the press tells about the item of
  /// that row. A control that answers the press in its own way — the tree
  /// opens a node by its marker — says that the press does not belong to the
  /// row.
  bool onItemPressed(int index, PointerEventArgs args) {
    selectionModel.select(index);
    return true;
  }

  /// Paints the row under the pointer.
  ///
  /// The control calls the method before it paints the chosen rows, so the
  /// chosen row stands over the row under the pointer.
  void paintItemHover(DrawingContext context) {
    final index = hoverIndex;
    if (index == null) return;
    if (selectionModel.selectedIndexes.contains(index)) return;
    final row = rowBoundsAt(index);
    if (row == null) return;
    paintRowPlate(context, row, resolvedHoverColor);
  }

  /// Paints the plate of a row.
  ///
  /// The plate stands inside the row, so it keeps the margin of the control
  /// away from the edges of the row, and the corners of it are rounded by
  /// the radius of the control.
  void paintRowPlate(DrawingContext context, Rect bounds, Color color) {
    final plate = rowPlate(bounds);
    if (plate.width <= 0 || plate.height <= 0) return;
    final radius = resolvedRowRadius;
    final paint = Paint(color);
    if (radius > 0) {
      context.drawRoundedRect(plate, radius, radius, paint);
      return;
    }
    context.drawRect(plate, paint);
  }

  void _pressed(PointerEventArgs args) {
    final index = indexAt(args.position);
    _pressedIndex = index;
    _pressBelongsToRow = false;
    if (index == null) return;
    focus();
    _pressBelongsToRow = onItemPressed(index, args);
  }

  void _clicked(GestureEventArgs args) {
    if (args.phase != GesturePhase.end) return;
    final index = _pressedIndex;
    final belongs = _pressBelongsToRow;
    _pressedIndex = null;
    _pressBelongsToRow = false;
    if (index == null || !belongs) return;
    final item = itemAt(index);
    if (item == null) return;
    emitItemPress(item, args.pressCount);
  }

  void _pointerMoved(MotionEventArgs args) {
    switch (args.phase) {
      case MotionPhase.enter:
      case MotionPhase.motion:
        _setPointerPosition(args.position);
      case MotionPhase.leave:
        _setPointerPosition(null);
    }
  }

  void _setPointerPosition(Point? position) {
    if (_pointerPosition == position) return;
    _pointerPosition = position;
    invalidatePaint();
  }
}

/// The click of a control that shows a list of items.
///
/// The gesture tells the control about the press, so the control chooses the
/// row under the pointer while the pointer is still down.
final class _ItemClickGesture extends ClickGesture {
  _ItemClickGesture({required this.onItemPressed});

  /// The control that answers the press.
  final void Function(PointerEventArgs args) onItemPressed;

  @override
  void onPressed(PointerEventArgs args) => onItemPressed(args);
}
