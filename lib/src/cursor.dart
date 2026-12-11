/// The shape of the pointer of the mouse.
///
/// The shape tells what the pointer does at the place where it stands: the
/// I-beam of a field of text, the hand over a link, the arrows of a border
/// that can be dragged. The system of the window draws the shape, so every
/// shape here is one that the system knows.
///
/// The values of the enum are the values of the ABI of the native part, so a
/// shape goes to the system as it is.
enum Cursor {
  /// The usual arrow.
  arrow,

  /// The I-beam of a field of text.
  text,

  /// The hourglass of a program that waits.
  wait,

  /// The spinner of a program that works but stays interactive.
  progress,

  /// The crosshair of a place that can be picked.
  crosshair,

  /// The four arrows of a thing that can be moved.
  move,

  /// The arrows that point left and right.
  ///
  /// The shape stands over a border that changes the width.
  resizeHorizontal,

  /// The arrows that point up and down.
  ///
  /// The shape stands over a border that changes the height.
  resizeVertical,

  /// The arrows that point up and left and down and right.
  resizeTopLeft,

  /// The arrows that point up and right and down and left.
  resizeTopRight,

  /// The hand that points at a link.
  pointer,

  /// The crossed circle of a place where nothing is allowed.
  notAllowed,
}
