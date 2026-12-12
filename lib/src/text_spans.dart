import 'text_layout.dart';
import 'text_style.dart';
import 'text_style_range.dart';

/// The spans of the layout for the ranges of the look.
///
/// The ranges may lie on top of each other, so the text is cut at the borders
/// of all of them, and the look of every piece of the text is the look of the
/// ranges that cover it. The range that comes first in the list is the base,
/// and the ranges that come after it lie on top of it.
///
/// The [styleOf] gives the look of a range: a range that names a tag takes the
/// look of the tag, and the look of the range itself comes on top of it.
List<TextLayoutSpan> layoutSpansOf(
  List<TextStyleRange> ranges,
  int start,
  int end, {
  TextStyle Function(TextStyleRange range)? styleOf,
}) {
  if (ranges.isEmpty) return const [];
  final borders = <int>{start, end};
  for (final range in ranges) {
    borders
      ..add(range.start.clamp(start, end))
      ..add(range.end.clamp(start, end));
  }
  final points = borders.toList()..sort();
  final spans = <TextLayoutSpan>[];
  for (var index = 0; index + 1 < points.length; index++) {
    final from = points[index];
    final to = points[index + 1];
    if (to <= from) continue;
    var style = TextStyle();
    for (final range in ranges) {
      if (!range.covers(from)) continue;
      style = style.merge(styleOf?.call(range) ?? range.style);
    }
    if (style.isEmpty) continue;
    spans.add(
      TextLayoutSpan(
        start: from - start,
        end: to - start,
        bold: style.bold == true,
        italic: style.italic == true,
        underline: style.underline == true,
        strikethrough: style.strikethrough == true,
        color: style.color,
      ),
    );
  }
  return spans;
}
