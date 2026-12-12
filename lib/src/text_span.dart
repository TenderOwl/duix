import 'geometry.dart';

/// One part of a text with a look of its own.
///
/// A span holds the text of its part and the look of that part. The look of a
/// span under another span is taken from the span that holds it, so a span
/// only tells what it changes: a span without a color takes the color of the
/// span above it, and a span with a bold text takes the bold look of it.
///
/// A span with children holds a text and the spans that follow it, so a text
/// with parts of its own is a tree of spans.
final class TextSpan {
  const TextSpan({
    this.text = '',
    this.children = const [],
    this.bold,
    this.italic,
    this.underline,
    this.strikethrough,
    this.color,
    this.href,
  });

  /// The text of the span.
  final String text;

  /// The spans that follow the text of the span.
  final List<TextSpan> children;

  /// Whether the text of the span is bold.
  ///
  /// A span without an answer takes the answer of the span that holds it.
  final bool? bold;

  /// Whether the text of the span is italic.
  ///
  /// A span without an answer takes the answer of the span that holds it.
  final bool? italic;

  /// Whether the text of the span is underlined.
  ///
  /// A span without an answer takes the answer of the span that holds it.
  final bool? underline;

  /// Whether the text of the span is struck through.
  ///
  /// A span without an answer takes the answer of the span that holds it.
  final bool? strikethrough;

  /// The color of the text of the span.
  ///
  /// A span without a color takes the color of the span that holds it.
  final Color? color;

  /// The target of the link of the span.
  ///
  /// A span with a target is a link: a click on it tells the control that the
  /// link was opened. A span under a span with a target is a link too.
  final String? href;

  /// The parts of the text of this span and of the spans under it.
  ///
  /// The parts hold the text of the leaves of the tree of the spans and the
  /// look of that text. The look of a leaf is taken from the spans above it.
  List<TextSpanPart> parts() {
    final parts = <TextSpanPart>[];
    _collect(parts, this, const _SpanLook(), 0);
    return parts;
  }

  /// The text of this span and of the spans under it.
  ///
  /// The text of the leaves of the tree of the spans, one after another.
  String get plainText {
    final buffer = StringBuffer();
    for (final part in parts()) {
      buffer.write(part.text);
    }
    return buffer.toString();
  }

  /// Gathers the parts of the text of the span and of the spans under it.
  ///
  /// The method gives back the offset behind the text it gathered, so the
  /// parts that stand next to each other follow one another.
  static int _collect(
    List<TextSpanPart> parts,
    TextSpan span,
    _SpanLook look,
    int offset,
  ) {
    final resolved = look.merge(span);
    if (span.text.isNotEmpty) {
      parts.add(
        TextSpanPart(
          text: span.text,
          start: offset,
          end: offset + span.text.length,
          bold: resolved.bold,
          italic: resolved.italic,
          underline: resolved.underline,
          strikethrough: resolved.strikethrough,
          color: resolved.color,
          href: resolved.href,
        ),
      );
      offset += span.text.length;
    }
    for (final child in span.children) {
      offset = _collect(parts, child, resolved, offset);
    }
    return offset;
  }
}

/// One part of the text of a tree of spans.
///
/// The part holds the text of a leaf of the tree and the look of that text.
/// The offsets of the part are the offsets of the text of the whole tree.
final class TextSpanPart {
  const TextSpanPart({
    required this.text,
    required this.start,
    required this.end,
    required this.bold,
    required this.italic,
    required this.underline,
    required this.strikethrough,
    required this.href,
    this.color,
  });

  /// The text of the part.
  final String text;

  /// The offset of the start of the part in the text of the whole tree.
  final int start;

  /// The offset behind the end of the part in the text of the whole tree.
  final int end;

  /// Whether the text of the part is bold.
  final bool bold;

  /// Whether the text of the part is italic.
  final bool italic;

  /// Whether the text of the part is underlined.
  final bool underline;

  /// Whether the text of the part is struck through.
  final bool strikethrough;

  /// The color of the text of the part.
  ///
  /// A part without a color takes the color of the text around it.
  final Color? color;

  /// The target of the link of the part.
  ///
  /// A part without a target is not a link.
  final String? href;
}

/// The look of a text with every part of it known.
final class _SpanLook {
  const _SpanLook({
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strikethrough = false,
    this.color,
    this.href,
  });

  final bool bold;
  final bool italic;
  final bool underline;
  final bool strikethrough;
  final Color? color;
  final String? href;

  /// The look of the span over the look of the span that holds it.
  ///
  /// The span only tells what it changes, so a part of the look that the span
  /// does not name keeps the value it had.
  _SpanLook merge(TextSpan span) => _SpanLook(
    bold: span.bold ?? bold,
    italic: span.italic ?? italic,
    underline: span.underline ?? underline,
    strikethrough: span.strikethrough ?? strikethrough,
    color: span.color ?? color,
    href: span.href ?? href,
  );
}
