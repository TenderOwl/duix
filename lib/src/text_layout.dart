import 'drawing.dart';
import 'ellipsize.dart';
import 'geometry.dart';

/// A position in a text string, expressed as a UTF-16 code unit offset.
final class TextPosition {
  const TextPosition(this.offset);

  final int offset;

  @override
  bool operator ==(Object other) =>
      other is TextPosition && other.offset == offset;

  @override
  int get hashCode => offset.hashCode;
}

/// One part of a text with a look of its own.
///
/// The offsets of the span are the offsets of the text in UTF-16 code units,
/// the same offsets the choice of a text and the caret of a field of text use.
final class TextLayoutSpan {
  const TextLayoutSpan({
    required this.start,
    required this.end,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strikethrough = false,
    this.color,
  });

  /// The offset of the start of the span in the text.
  final int start;

  /// The offset behind the end of the span in the text.
  final int end;

  /// Whether the text of the span is bold.
  final bool bold;

  /// Whether the text of the span is italic.
  final bool italic;

  /// Whether the text of the span is underlined.
  final bool underline;

  /// Whether the text of the span is struck through.
  final bool strikethrough;

  /// The color of the text of the span.
  ///
  /// A span without a color takes the color of the text it belongs to.
  final Color? color;

  @override
  bool operator ==(Object other) =>
      other is TextLayoutSpan &&
      other.start == start &&
      other.end == end &&
      other.bold == bold &&
      other.italic == italic &&
      other.underline == underline &&
      other.strikethrough == strikethrough &&
      other.color == color;

  @override
  int get hashCode =>
      Object.hash(start, end, bold, italic, underline, strikethrough, color);
}

/// A place in a text that holds an object instead of letters.
///
/// The object takes a box of its own size, and the letters that stand for it
/// in the text are not drawn: they are only a sign that keeps the offsets of
/// the text and of the ranges true. The backend puts the box of the object
/// where the sign stands.
final class TextLayoutPlaceholder {
  const TextLayoutPlaceholder({
    required this.start,
    required this.end,
    required this.width,
    required this.height,
  });

  /// The offset of the start of the place in the text.
  final int start;

  /// The offset behind the end of the place in the text.
  final int end;

  /// The width of the box of the object.
  final double width;

  /// The height of the box of the object.
  final double height;

  @override
  bool operator ==(Object other) =>
      other is TextLayoutPlaceholder &&
      other.start == start &&
      other.end == end &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(start, end, width, height);
}

/// Immutable inputs that uniquely identify a cached text layout.
final class TextLayoutOptions {
  const TextLayoutOptions({
    required this.text,
    required this.fontSize,
    required this.maxWidth,
    required this.scale,
    this.fontFamily,
    this.fontWeight = normalFontWeight,
    this.alignment = TextAlignment.start,
    this.direction = FlowDirection.leftToRight,
    this.ellipsize = Ellipsize.none,
    this.spans = const [],
    this.placeholders = const [],
  });

  /// The weight of a text that is not bold.
  static const int normalFontWeight = 400;

  /// The weight of a text that is half bold.
  ///
  /// The weight of 600 is the weight of the title of a dialog and of the
  /// caption of a window: the text stands out of the text around it without
  /// the weight of a bold text, which is a shout.
  static const int semiBoldFontWeight = 600;

  /// The weight of a text that is bold.
  static const int boldFontWeight = 700;

  final String text;
  final String? fontFamily;
  final double fontSize;

  /// The weight of the font of the text, from 100 to 900.
  ///
  /// The weight of a font is the thickness of its strokes: 400 is the weight
  /// of a text that rests and 700 the weight of a bold text. A font that has
  /// no face of the given weight takes the closest one it has.
  final int fontWeight;

  final double maxWidth;
  final double scale;
  final TextAlignment alignment;

  /// The way the text is cut when it does not fit the width.
  ///
  /// The cut text takes the ellipsis in place of the part it lost, and the
  /// text of the layout is the cut text.
  final Ellipsize ellipsize;

  /// The direction the layout of the text follows.
  ///
  /// The direction decides where the start of the text is, so the logical
  /// alignment follows it.
  final FlowDirection direction;

  /// The parts of the text with a look of their own.
  ///
  /// The parts of the text without a span take the look of the text itself.
  final List<TextLayoutSpan> spans;

  /// The places of the text that hold an object.
  ///
  /// The places of the text without a placeholder hold letters.
  final List<TextLayoutPlaceholder> placeholders;

  @override
  bool operator ==(Object other) =>
      other is TextLayoutOptions &&
      other.text == text &&
      other.fontFamily == fontFamily &&
      other.fontSize == fontSize &&
      other.fontWeight == fontWeight &&
      other.maxWidth == maxWidth &&
      other.scale == scale &&
      other.alignment == alignment &&
      other.direction == direction &&
      other.ellipsize == ellipsize &&
      _sameSpans(other.spans, spans) &&
      _samePlaceholders(other.placeholders, placeholders);

  @override
  int get hashCode => Object.hash(
    text,
    fontFamily,
    fontSize,
    fontWeight,
    maxWidth,
    scale,
    alignment,
    direction,
    ellipsize,
    Object.hashAll(spans),
    Object.hashAll(placeholders),
  );

  /// Whether the two lists of spans hold the same spans in the same order.
  static bool _sameSpans(
    List<TextLayoutSpan> first,
    List<TextLayoutSpan> second,
  ) {
    if (identical(first, second)) return true;
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      if (first[index] != second[index]) return false;
    }
    return true;
  }

  /// Whether the two lists of places hold the same places in the same order.
  static bool _samePlaceholders(
    List<TextLayoutPlaceholder> first,
    List<TextLayoutPlaceholder> second,
  ) {
    if (identical(first, second)) return true;
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      if (first[index] != second[index]) return false;
    }
    return true;
  }
}

/// The alignment of the text as the backend expects it.
///
/// The backends draw the text with an absolute alignment, so the logical
/// alignment is resolved for the direction of the layout: left is 0, center
/// is 1 and right is 2.
int resolveTextAlignment(TextAlignment alignment, FlowDirection direction) {
  return switch (alignment) {
    TextAlignment.start => direction == FlowDirection.rightToLeft ? 2 : 0,
    TextAlignment.center => 1,
    TextAlignment.end => direction == FlowDirection.rightToLeft ? 0 : 2,
  };
}

/// Backend-independent text measurement, drawing and editing geometry.
///
/// Implementations own their native resources. Calling [dispose] releases
/// those resources; all other members throw [StateError] after disposal.
abstract interface class TextLayout {
  double get width;
  double get height;
  double get baseline;
  bool get isDisposed;

  void draw(
    DrawingContext context,
    Point position, {
    Paint paint = const Paint(Color(0xFF000000)),
  });
  TextPosition hitTest(Point position);
  Rect caretRect(int offset);
  List<Rect> selectionRects(int start, int end);

  /// The index of the span under the point.
  ///
  /// The index is the place of the span in the list of the spans of the
  /// layout, and it is -1 when the point stands outside of the spans.
  int spanAt(Point position);

  /// The boxes of the objects of the text.
  ///
  /// The boxes stand in the order of the places of the objects in the text, so
  /// the box with the index of a place belongs to the object of that place.
  List<Rect> placeholderRects();

  /// Releases the layout. Safe to call more than once.
  void dispose();
}

abstract interface class TextLayoutFactory {
  /// Creates a layout with a single, explicit owner.
  TextLayout create(TextLayoutOptions options);
}

/// A text layout without a room for the text.
///
/// A control that is measured with no room for its text asks for a layout that
/// has no size: there is nothing to draw and nothing to measure, and the
/// backend is not asked for a layout that it cannot build.
final class EmptyTextLayout implements TextLayout {
  const EmptyTextLayout();

  @override
  double get width => 0;

  @override
  double get height => 0;

  @override
  double get baseline => 0;

  @override
  bool get isDisposed => false;

  @override
  void draw(
    DrawingContext context,
    Point position, {
    Paint paint = const Paint(Color(0xFF000000)),
  }) {}

  @override
  TextPosition hitTest(Point position) => const TextPosition(0);

  @override
  Rect caretRect(int offset) => Rect.zero;

  @override
  List<Rect> selectionRects(int start, int end) => const [];

  @override
  int spanAt(Point position) => -1;

  @override
  List<Rect> placeholderRects() => const [];

  @override
  void dispose() {}
}

/// A text layout that is reused while its options stay equal.
///
/// The layout of a text is expensive, so a control keeps the layout of its
/// text and hands it out again as long as the text, the size of the font, the
/// scale, the direction and the backend stay the same.
final class CachedTextLayout {
  TextLayout? _layout;
  TextLayoutOptions? _options;
  TextLayoutFactory? _factory;

  /// The layout of the moment, if there is one.
  TextLayout? get current => _layout;

  /// Whether the layout was made for the options and the factory.
  bool matches(TextLayoutOptions options, TextLayoutFactory factory) {
    final layout = _layout;
    return layout != null &&
        !layout.isDisposed &&
        identical(_factory, factory) &&
        _options == options;
  }

  /// The layout for the options.
  ///
  /// The layout of the moment is returned when it was made for the options,
  /// otherwise the old one is released and a new one is made.
  TextLayout resolve(TextLayoutOptions options, TextLayoutFactory factory) {
    if (matches(options, factory)) return _layout!;
    dispose();
    final created = factory.create(options);
    _layout = created;
    _options = options;
    _factory = factory;
    return created;
  }

  /// Releases the layout.
  void dispose() {
    _layout?.dispose();
    _layout = null;
    _options = null;
    _factory = null;
  }
}
