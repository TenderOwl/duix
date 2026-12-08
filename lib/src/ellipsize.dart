/// The way a text is cut when it does not fit the room it has.
///
/// The ellipsis says where the cut part of the text goes: the ellipsis stands
/// at the start of the text, in its middle or at its end. A text without an
/// ellipsis is not cut at all.
///
/// The modes are the modes of GTK: `GtkEllipsizeMode` knows `none`, `start`,
/// `middle` and `end`, and the classes of CSS of GTK name them the same way.
enum Ellipsize {
  /// The text is not cut.
  none,

  /// The text is cut at its start, and the ellipsis takes the place of the
  /// cut part.
  start,

  /// The text is cut in its middle, and the ellipsis takes the place of the
  /// cut part.
  middle,

  /// The text is cut at its end, and the ellipsis takes the place of the cut
  /// part.
  end,
}
