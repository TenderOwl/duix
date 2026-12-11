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
  ///
  /// The spans are the parts of the text with a look of their own. The parts
  /// of the text without a span take the look of the text itself.
  TextLayout textLayout({
    required String text,
    required double fontSize,
    required double maxWidth,
    TextAlignment alignment = TextAlignment.start,
    List<TextLayoutSpan> spans = const [],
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
      alignment: alignment,
      direction: flowDirection,
      ellipsize: ellipsize,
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
    TextAlignment alignment = TextAlignment.start,
  }) {
    // A control without a room for its text has no text.
    if (maxWidth.isNaN || maxWidth <= 0) return const EmptyTextLayout();
    final factory = textLayoutFactory;
    final options = TextLayoutOptions(
      text: text,
      fontSize: fontSize,
      maxWidth: maxWidth,
      scale: window?.displayScale ?? 1,
      alignment: alignment,
      direction: flowDirection,
      ellipsize: ellipsize,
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
}
