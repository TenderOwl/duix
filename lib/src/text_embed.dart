/// An object inside the text of a document.
///
/// The embed takes a piece of the text: the range from [start] to [end] holds
/// the sign of the object, and the layout puts the object in its place. The
/// sign keeps the length of the text and the length of the ranges true, so
/// the caret and the choice walk over an object as they walk over a letter.
final class TextEmbed {
  /// Creates an object of the document.
  TextEmbed({
    required this.id,
    required this.type,
    required this.start,
    required this.end,
    Map<String, Object?>? attributes,
  }) : attributes = Map.unmodifiable(attributes ?? const <String, Object?>{});

  /// The sign that stands for an object in the text.
  static const objectCharacter = '\u{FFFC}';

  /// The name of the object, which tells it from the other objects.
  final String id;

  /// The kind of the object: `image`, `video`, `audio`, `widget`, `formula`.
  ///
  /// The kind that the toolkit does not know is kept and written back as it
  /// is.
  final String type;

  /// The place where the object begins.
  int start;

  /// The place where the object ends.
  int end;

  /// The attributes of the object: the path of a picture, the width of it.
  final Map<String, Object?> attributes;

  @override
  String toString() => 'TextEmbed($id, $type, $start, $end)';
}
