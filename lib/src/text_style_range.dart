import 'text_style.dart';

/// A piece of the text of a document that has a look of its own.
///
/// The range may name a tag, and it may carry a look of its own. When it
/// names a tag, the look of the tag comes first and the look of the range
/// comes on top of it.
final class TextStyleRange {
  /// Creates a range of the text.
  TextStyleRange({
    required this.start,
    required this.end,
    this.tag,
    TextStyle? style,
  }) : style = style ?? TextStyle();

  /// The place where the range begins.
  int start;

  /// The place where the range ends.
  int end;

  /// The name of the tag of the range.
  final String? tag;

  /// The look of the range.
  final TextStyle style;

  /// Whether the place is inside the range.
  bool covers(int offset) => offset >= start && offset < end;

  @override
  String toString() => 'TextStyleRange($start, $end, $tag)';
}
