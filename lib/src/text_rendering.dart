import 'drawing.dart';
import 'ellipsize.dart';
import 'geometry.dart';
import 'headless_text_layout.dart';
import 'text_layout.dart';
import 'ui_element.dart';

/// The text of a control that draws the text on its own.
///
/// A control that shows a text keeps the layout of that text and hands it out
/// again as long as the text, the size of the font, the direction and the
/// backend stay the same. The layout is measured in logical units, and the
/// backend of the window shapes the text.
mixin TextRendering on UIElement {
  static const _headlessFactory = HeadlessTextLayoutFactory();

  final CachedTextLayout _textLayout = CachedTextLayout();
  final _namedLayouts = <String, CachedTextLayout>{};

  /// The factory that builds the layouts of the texts.
  ///
  /// The factory comes from the window of the control, and a control that is
  /// not in a window yet uses the headless factory. A control that keeps the
  /// layouts of many texts of its own takes the factory from here, so the
  /// layouts are built the same way as the text of the control.
  TextLayoutFactory get textLayoutFactory =>
      window?.textLayoutFactory ?? _headlessFactory;

  /// The layout of the text for the given room.
  ///
  /// The room is the width the text may take. An infinite width lets the text
  /// take as much room as it needs, a finite one wraps the text.
  ///
  /// The text is cut when it does not fit the room and the element names an
  /// ellipsis: the cut text takes the ellipsis in place of the part it lost.
  /// A call that names an ellipsis of its own takes that one, whatever the
  /// element says.
  ///
  /// The spans are the parts of the text with a look of their own. The parts
  /// of the text without a span take the look of the text itself.
  TextLayout textLayout({
    required String text,
    required double fontSize,
    required double maxWidth,
    String? fontFamily,
    int fontWeight = TextLayoutOptions.normalFontWeight,
    TextAlignment alignment = TextAlignment.start,
    List<TextLayoutSpan> spans = const [],
    Ellipsize? ellipsize,
  }) {
    // A control without a room for its text has no text: the backend cannot
    // build a layout without a width, and there is nothing to draw anyway.
    if (maxWidth.isNaN || maxWidth <= 0) return const EmptyTextLayout();
    final factory = textLayoutFactory;
    final options = TextLayoutOptions(
      text: text,
      fontSize: fontSize,
      maxWidth: maxWidth,
      scale: window?.displayScale ?? 1,
      fontFamily: fontFamily,
      fontWeight: fontWeight,
      alignment: alignment,
      direction: flowDirection,
      ellipsize: ellipsize ?? this.ellipsize,
      spans: spans,
    );
    return _textLayout.resolve(options, factory);
  }

  /// The layout of a text that stands beside the main text of the control.
  ///
  /// The layout of a named text is kept apart from the layout of the main
  /// text, so the texts of a control do not throw the layout of each other
  /// away. A control that shows a label and a hotkey lays both of them out.
  TextLayout namedTextLayout({
    required String name,
    required String text,
    required double fontSize,
    required double maxWidth,
    String? fontFamily,
    int fontWeight = TextLayoutOptions.normalFontWeight,
    TextAlignment alignment = TextAlignment.start,
    Ellipsize? ellipsize,
  }) {
    // A control without a room for its text has no text.
    if (maxWidth.isNaN || maxWidth <= 0) return const EmptyTextLayout();
    final factory = textLayoutFactory;
    final options = TextLayoutOptions(
      text: text,
      fontSize: fontSize,
      maxWidth: maxWidth,
      scale: window?.displayScale ?? 1,
      fontFamily: fontFamily,
      fontWeight: fontWeight,
      alignment: alignment,
      direction: flowDirection,
      ellipsize: ellipsize ?? this.ellipsize,
    );
    final cache = _namedLayouts.putIfAbsent(name, CachedTextLayout.new);
    return cache.resolve(options, factory);
  }

  /// Releases the layout of the text.
  ///
  /// A control calls it when it leaves the window and when it is disposed, so
  /// that the native resources of the layout do not live longer than the
  /// control itself.
  void releaseTextLayout() {
    _textLayout.dispose();
    for (final cache in _namedLayouts.values) {
      cache.dispose();
    }
    _namedLayouts.clear();
  }

  /// Draws a text inside the bounds of the control.
  ///
  /// The text of a control never leaves the bounds of the control: the part
  /// of the text that does not fit is cut by the edge of the control. A text
  /// that names an ellipsis is cut with the ellipsis in place of the part it
  /// lost, and a text that names none is cut by the edge.
  ///
  /// The area of the cut is the bounds of the control, or the given one when
  /// the text stands in a part of them. A text that fits the area is drawn as
  /// it is, and only a text that does not fit is cut.
  void drawTextInside(
    DrawingContext context,
    TextLayout layout, {
    required Point position,
    Rect? clip,
    Paint paint = const Paint(Color(0xFF000000)),
  }) {
    if (layout.width <= 0 || layout.height <= 0) return;
    final area = clip ?? bounds;
    if (area.width <= 0 || area.height <= 0) return;
    if (layout.height <= area.height && layout.width <= area.width) {
      layout.draw(context, position, paint: paint);
      return;
    }
    context.pushClipRect(area);
    try {
      layout.draw(context, position, paint: paint);
    } finally {
      context.popClip();
    }
  }

  /// The share of the size of the font that the height of a capital letter
  /// takes.
  ///
  /// The eye takes the middle of the capitals of a text for its middle, and
  /// not the middle of the box of the line with its space under the letters.
  static const double capHeightShare = 0.7;

  /// The top of a text of one line whose capitals stand in the middle of
  /// [rect].
  ///
  /// The middle of the capitals is the middle of the rectangle, so a text
  /// stands in the middle of a round badge or next to the mark of a control
  /// without the space under the letters pushing it up. A text of many lines
  /// is centered as a block.
  double opticalTextTop(Rect rect, TextLayout layout, double fontSize) {
    if (layout.height > fontSize * 1.6) {
      return rect.top + (rect.height - layout.height) / 2;
    }
    final middle = rect.top + rect.height / 2;
    return middle - (layout.baseline - fontSize * capHeightShare / 2);
  }
}
