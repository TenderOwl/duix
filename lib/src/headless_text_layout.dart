import 'dart:math' as math;

import 'drawing.dart';
import 'ellipsize.dart';
import 'geometry.dart';
import 'text_layout.dart';

/// The character that stands for the cut part of the text.
const _ellipsis = '…';

/// Deterministic text layout for unit tests and non-native rendering.
final class HeadlessTextLayoutFactory implements TextLayoutFactory {
  const HeadlessTextLayoutFactory();

  @override
  TextLayout create(TextLayoutOptions options) => HeadlessTextLayout._(options);
}

final class HeadlessTextLayout implements TextLayout {
  HeadlessTextLayout._(this.options)
    : _lineHeight = options.fontSize * 1.3,
      _characterWidth = options.fontSize * 0.6 {
    if (options.fontSize <= 0 || !options.fontSize.isFinite) {
      throw ArgumentError.value(options.fontSize, 'fontSize');
    }
    if (options.maxWidth < 0 || options.maxWidth.isNaN) {
      throw ArgumentError.value(options.maxWidth, 'maxWidth');
    }
    if (options.scale <= 0 || !options.scale.isFinite) {
      throw ArgumentError.value(options.scale, 'scale');
    }
    final pieces = _cutPieces(
      options.text,
      options.maxWidth,
      _characterWidth,
      options.ellipsize,
    );
    _text = _textOf(pieces, options.text);
    _spans = _cutSpans(options.spans, pieces);
    _lines = _wrapLines(_text, options.maxWidth, _characterWidth);
  }

  final TextLayoutOptions options;

  /// The text of the layout.
  ///
  /// The text is the cut text when the element names an ellipsis, so the
  /// offsets of the layout are the offsets of the text on the screen.
  late final String _text;

  /// The spans of the text with their look.
  ///
  /// The offsets of the spans are the offsets of the cut text.
  late final List<_HeadlessSpan> _spans;

  /// The visual lines of the text.
  ///
  /// A logical line is broken into the pieces that fit into the width of the
  /// layout, so the lines of the layout are the lines of the screen.
  late final List<_HeadlessLine> _lines;
  final double _lineHeight;
  final double _characterWidth;
  bool _isDisposed = false;

  /// The pieces of the text that stay after the cut.
  ///
  /// The pieces are the parts of the text that stayed and the ellipsis that
  /// stands in place of the part the text lost. The offsets of the pieces are
  /// the offsets of the text before the cut.
  static List<_HeadlessPiece> _cutPieces(
    String text,
    double maxWidth,
    double characterWidth,
    Ellipsize ellipsize,
  ) {
    final line = text.split('\n').first;
    if (ellipsize == Ellipsize.none) {
      return [_HeadlessPiece(0, text.length)];
    }
    if (!maxWidth.isFinite || characterWidth <= 0) {
      return [_HeadlessPiece(0, line.length)];
    }
    final fit = math.max(1, (maxWidth / characterWidth).floor());
    final total = line.length;
    if (total <= fit) {
      return [_HeadlessPiece(0, line.length)];
    }
    // The ellipsis takes one character of the room.
    final room = fit - 1;
    final head = (room + 1) ~/ 2;
    final tail = room - head;
    return switch (ellipsize) {
      Ellipsize.none => [_HeadlessPiece(0, line.length)],
      Ellipsize.end => [
        _HeadlessPiece(0, room),
        const _HeadlessPiece.ellipsis(),
      ],
      Ellipsize.start => [
        const _HeadlessPiece.ellipsis(),
        _HeadlessPiece(total - room, total),
      ],
      Ellipsize.middle =>
        tail <= 0
            ? [_HeadlessPiece(0, room), const _HeadlessPiece.ellipsis()]
            : [
                _HeadlessPiece(0, head),
                const _HeadlessPiece.ellipsis(),
                _HeadlessPiece(total - tail, total),
              ],
    };
  }

  /// The text of the pieces of the cut.
  static String _textOf(List<_HeadlessPiece> pieces, String text) {
    final buffer = StringBuffer();
    for (final piece in pieces) {
      if (piece.isEllipsis) {
        buffer.write(_ellipsis);
      } else {
        buffer.write(text.substring(piece.start, piece.end));
      }
    }
    return buffer.toString();
  }

  /// The spans of the cut text.
  ///
  /// Every span is cut where the text is cut, so a span that lost a part of
  /// its text keeps the part that stayed. The place of a span stays the place
  /// it had in the list of the caller.
  static List<_HeadlessSpan> _cutSpans(
    List<TextLayoutSpan> spans,
    List<_HeadlessPiece> pieces,
  ) {
    final cut = <_HeadlessSpan>[];
    var cursor = 0;
    for (final piece in pieces) {
      if (piece.isEllipsis) {
        cursor += _ellipsis.length;
        continue;
      }
      final partStart = cursor;
      cursor += piece.end - piece.start;
      for (var place = 0; place < spans.length; place++) {
        final span = spans[place];
        final start = math.max(span.start, piece.start);
        final end = math.min(span.end, piece.end);
        if (start >= end) continue;
        cut.add(
          _HeadlessSpan(
            TextLayoutSpan(
              start: partStart + (start - piece.start),
              end: partStart + (end - piece.start),
              bold: span.bold,
              italic: span.italic,
              underline: span.underline,
              color: span.color,
            ),
            place,
          ),
        );
      }
    }
    return cut;
  }

  /// Breaks the text into the lines that fit into the width of the layout.
  static List<_HeadlessLine> _wrapLines(
    String text,
    double maxWidth,
    double characterWidth,
  ) {
    final lines = <_HeadlessLine>[];
    var offset = 0;
    for (final content in text.split('\n')) {
      if (content.isEmpty) {
        lines.add(_HeadlessLine(offset, offset));
        offset += 1;
        continue;
      }
      final fit = maxWidth.isFinite && characterWidth > 0
          ? math.max(1, (maxWidth / characterWidth).floor())
          : content.length;
      var start = 0;
      while (start < content.length) {
        var end = math.min(start + fit, content.length);
        if (end < content.length) {
          // The line breaks at the last space of the piece, so a word is not
          // split when it fits.
          final space = content.lastIndexOf(' ', end - 1);
          if (space > start) end = space;
        }
        lines.add(_HeadlessLine(offset + start, offset + end));
        start = end;
        while (start < content.length && content[start] == ' ') {
          start++;
        }
      }
      offset += content.length + 1;
    }
    return lines;
  }

  @override
  double get width {
    _checkNotDisposed();
    return math.min(_textWidth, options.maxWidth);
  }

  /// The width of the longest line, without the limit of the layout.
  double get _textWidth => _lines.fold<double>(
    0,
    (maximum, line) => math.max(maximum, line.length * _characterWidth),
  );

  /// The distance between the left edge of the layout and the text.
  ///
  /// The text is aligned inside the layout the way the backend does it: the
  /// logical alignment is resolved for the direction of the layout, so the
  /// text of a right to left layout starts at the right edge.
  double get _alignmentOffset {
    final textWidth = _textWidth;
    final available = options.maxWidth.isFinite ? options.maxWidth : textWidth;
    final free = math.max(0.0, available - textWidth);
    return switch (resolveTextAlignment(options.alignment, options.direction)) {
      1 => free / 2,
      2 => free,
      _ => 0.0,
    };
  }

  @override
  double get height {
    _checkNotDisposed();
    return _lines.length * _lineHeight;
  }

  @override
  double get baseline {
    _checkNotDisposed();
    return options.fontSize;
  }

  @override
  bool get isDisposed => _isDisposed;

  @override
  void draw(
    DrawingContext context,
    Point position, {
    Paint paint = const Paint(Color(0xFF000000)),
  }) {
    _checkNotDisposed();
    for (var index = 0; index < _lines.length; index++) {
      final line = _lines[index];
      if (line.length == 0) continue;
      final top = position.y + index * _lineHeight;
      if (_spans.isEmpty) {
        context.drawText(
          _text.substring(line.start, line.end),
          Point(position.x + _alignmentOffset, top),
          fontSize: options.fontSize,
          color: paint.color,
          alignment: options.alignment,
        );
        continue;
      }
      // The line is drawn piece by piece, so a span with a color of its own
      // keeps its color.
      for (final run in _runsOfLine(line)) {
        context.drawText(
          _text.substring(run.start, run.end),
          Point(
            position.x +
                _alignmentOffset +
                (run.start - line.start) * _characterWidth,
            top,
          ),
          fontSize: options.fontSize,
          color: run.color ?? paint.color,
          alignment: options.alignment,
        );
      }
    }
  }

  /// The parts of the line that are drawn with a color of their own.
  ///
  /// The parts of the line without a span take the color of the text.
  List<_HeadlessRun> _runsOfLine(_HeadlessLine line) {
    final runs = <_HeadlessRun>[];
    var cursor = line.start;
    for (final entry in _spans) {
      final span = entry.span;
      if (span.end <= cursor) continue;
      final start = span.start.clamp(line.start, line.end);
      final end = span.end.clamp(line.start, line.end);
      if (start >= end) continue;
      if (start > cursor) {
        runs.add(_HeadlessRun(cursor, start, null));
      }
      runs.add(_HeadlessRun(start, end, span.color));
      cursor = end;
    }
    if (cursor < line.end) {
      runs.add(_HeadlessRun(cursor, line.end, null));
    }
    return runs;
  }

  @override
  TextPosition hitTest(Point position) {
    _checkNotDisposed();
    final lineIndex = (position.y / _lineHeight).floor().clamp(
      0,
      _lines.length - 1,
    );
    final line = _lines[lineIndex];
    final column = _characterWidth == 0
        ? 0
        : ((position.x - _alignmentOffset) / _characterWidth).round().clamp(
            0,
            line.length,
          );
    return TextPosition(line.start + column);
  }

  @override
  Rect caretRect(int offset) {
    _checkNotDisposed();
    _checkOffset(offset);
    final index = _lineIndexAt(offset);
    final line = _lines[index];
    final column = (offset - line.start).clamp(0, line.length);
    return Rect.fromLTWH(
      column * _characterWidth + _alignmentOffset,
      index * _lineHeight,
      0,
      _lineHeight,
    );
  }

  @override
  List<Rect> selectionRects(int start, int end) {
    _checkNotDisposed();
    _checkOffset(start);
    _checkOffset(end);
    if (start > end) {
      throw RangeError('Selection start must not exceed selection end.');
    }
    if (start == end) return const [];

    final rects = <Rect>[];
    for (var index = 0; index < _lines.length; index++) {
      final line = _lines[index];
      final selectionStart = math.max(start, line.start);
      final selectionEnd = math.min(end, line.end);
      if (selectionStart >= selectionEnd) continue;
      rects.add(
        Rect.fromLTWH(
          (selectionStart - line.start) * _characterWidth + _alignmentOffset,
          index * _lineHeight,
          (selectionEnd - selectionStart) * _characterWidth,
          _lineHeight,
        ),
      );
    }
    return List<Rect>.unmodifiable(rects);
  }

  @override
  int spanAt(Point position) {
    _checkNotDisposed();
    if (_spans.isEmpty) return -1;
    final offset = hitTest(position).offset;
    for (final entry in _spans) {
      final span = entry.span;
      if (offset >= span.start && offset < span.end) return entry.place;
    }
    return -1;
  }

  /// The index of the line that holds the offset.
  int _lineIndexAt(int offset) {
    var index = 0;
    for (var position = 0; position < _lines.length; position++) {
      if (_lines[position].start > offset) break;
      index = position;
    }
    return index;
  }

  @override
  void dispose() {
    _isDisposed = true;
  }

  void _checkOffset(int offset) {
    if (offset < 0 || offset > _text.length) {
      throw RangeError.range(offset, 0, _text.length, 'offset');
    }
  }

  void _checkNotDisposed() {
    if (_isDisposed) throw StateError('The text layout is disposed.');
  }
}

/// A line of the text with the offsets it covers.
final class _HeadlessLine {
  const _HeadlessLine(this.start, this.end);

  /// The offset of the first character of the line.
  final int start;

  /// The offset behind the last character of the line.
  final int end;

  int get length => end - start;
}

/// One piece of the text after the cut.
final class _HeadlessPiece {
  const _HeadlessPiece(this.start, this.end) : isEllipsis = false;

  const _HeadlessPiece.ellipsis() : start = 0, end = 0, isEllipsis = true;

  /// The offset of the start of the piece in the text before the cut.
  final int start;

  /// The offset behind the end of the piece in the text before the cut.
  final int end;

  /// Whether the piece is the ellipsis that stands for the lost part.
  final bool isEllipsis;
}

/// One span of the cut text with the place it had in the list of the caller.
final class _HeadlessSpan {
  const _HeadlessSpan(this.span, this.place);

  final TextLayoutSpan span;

  /// The place of the span in the list of the spans of the caller.
  final int place;
}

/// One part of a line that is drawn with a color of its own.
final class _HeadlessRun {
  const _HeadlessRun(this.start, this.end, this.color);

  final int start;
  final int end;

  /// The color of the part, or null when the part takes the color of the text.
  final Color? color;
}
