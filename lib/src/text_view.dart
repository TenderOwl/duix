import 'dart:math' as math;

import 'control_template.dart';
import 'document.dart';
import 'document_block.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'headless_text_layout.dart';
import 'observable.dart';
import 'properties.dart';
import 'scroll_bar.dart';
import 'semantics.dart';
import 'size_request.dart';
import 'state_value.dart';
import 'syntax_registry.dart';
import 'template_part.dart';
import 'templated_control.dart';
import 'text_buffer.dart';
import 'text_embed.dart';
import 'text_layout.dart';
import 'text_lines.dart';
import 'text_spans.dart';
import 'text_style.dart';
import 'text_style_range.dart';
import 'ui_element.dart';

/// The maker of the widget of an object of a document.
///
/// The control asks for the widget of an object when the object shows up for
/// the first time, and the widget stays with the control until the object is
/// gone from the document. The maker answers with null when it has no widget
/// for the object.
typedef TextEmbedBuilder = UIElement? Function(TextEmbed embed);

/// The painter of an object of a document.
///
/// The painter draws the object in the box that the object takes in the text.
typedef TextEmbedPainter =
    void Function(DrawingContext context, TextEmbed embed, Rect rect);

/// The control that shows a document and lets a person write it.
///
/// The control shows the blocks of the document one under another. Every block
/// is a paragraph of the layout of the text, and the look of its parts comes
/// from the ranges of the document: the ranges that fall inside the block
/// become the spans of the paragraph. The attributes of the block give its
/// size of the font, its margin and its indent.
///
/// The choice and the caret are the choice and the caret of the buffer of the
/// document, so the text of the document and the text that is on the screen are
/// always the same.
final class TextView extends TemplatedControl {
  /// Creates a control that shows a document.
  TextView({
    Document? document,
    double fontSize = 14,
    String? fontFamily,
    Color? color,
    Color? background,
    Color? selectionColor,
    Color? caretColor,
    Color? compositionColor,
    Color? compositionUnderlineColor,
    EdgeInsets? padding,
    bool readOnly = false,
  }) : _document = document ?? Document(),
       _readOnly = readOnly {
    _contentPart = TemplatePart('content', this);
    registerPart('content', _contentPart);
    _scrollBar = ScrollBar(orientation: Orientation.vertical);
    registerPart('verticalScrollBar', _scrollBar);
    _scrollBar.addPropertyListener(_scrollBarChanged);
    _lines = TextLineLayouts(
      builder: _buildLine,
      lookOf: _lookOf,
      fallbackHeightOf: _fallbackHeightOf,
      spacingAfter: _spacingAfter,
    );
    setValue(fontSizeProperty, fontSize);
    setValue(fontFamilyProperty, fontFamily);
    if (padding != null) setValue(paddingProperty, padding);
    if (color != null) setValue(colorProperty, StateValue.constant(color));
    if (background != null) {
      setValue(backgroundProperty, StateValue.constant(background));
    }
    if (selectionColor != null) {
      setValue(selectionColorProperty, StateValue.constant(selectionColor));
    }
    if (caretColor != null) {
      setValue(caretColorProperty, StateValue.constant(caretColor));
    }
    if (compositionColor != null) {
      setValue(compositionColorProperty, StateValue.constant(compositionColor));
    }
    if (compositionUnderlineColor != null) {
      setValue(
        compositionUnderlineColorProperty,
        StateValue.constant(compositionUnderlineColor),
      );
    }
    _document.addPropertyListener(_documentChanged);
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.pointerMove, _pointerMove);
    addHandler(UIElement.pointerUp, _pointerUp);
    addHandler(UIElement.textInput, _textInput);
    addHandler(UIElement.textEditing, _textEditing);
    addHandler(UIElement.keyDown, _keyDown);
    addHandler(UIElement.mouseWheel, _mouseWheel);
  }

  /// The template of the control.
  static const templateProperty =
      DuiProperty<TextView, ControlTemplate<TextView>?>(
        name: 'template',
        defaultValue: null,
        affectsMeasure: true,
        affectsPaint: true,
      );

  /// The size of the font of the text.
  static const fontSizeProperty = DuiProperty<TextView, double>(
    name: 'fontSize',
    defaultValue: 14,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The family of the font of the text.
  ///
  /// The family names the font of the text, and the system falls back to the
  /// font of its own when it has no font of that family. A block of code
  /// takes the font of a monospace family whatever the family of the text is.
  static const fontFamilyProperty = DuiProperty<TextView, String?>(
    name: 'fontFamily',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the text.
  static const colorProperty = DuiProperty<TextView, StateValue<Color>>(
    name: 'color',
    defaultValue: StateValue.constant(Color(0xFF000000)),
    affectsPaint: true,
  );

  /// The background of the control.
  static const backgroundProperty = DuiProperty<TextView, StateValue<Color>>(
    name: 'background',
    defaultValue: StateValue.constant(Color(0xFFFFFFFF)),
    affectsPaint: true,
  );

  /// The color of the selected text.
  static const selectionColorProperty =
      DuiProperty<TextView, StateValue<Color>>(
        name: 'selectionColor',
        defaultValue: StateValue.constant(Color(0x5580CFFF)),
        affectsPaint: true,
      );

  /// The color of the caret.
  static const caretColorProperty = DuiProperty<TextView, StateValue<Color>>(
    name: 'caretColor',
    defaultValue: StateValue.constant(Color(0xFF202020)),
    affectsPaint: true,
  );

  /// The color of the text that the input method composes.
  static const compositionColorProperty =
      DuiProperty<TextView, StateValue<Color>>(
        name: 'compositionColor',
        defaultValue: StateValue.constant(Color(0x5599CCFF)),
        affectsPaint: true,
      );

  /// The color of the underline under the composed text.
  static const compositionUnderlineColorProperty =
      DuiProperty<TextView, StateValue<Color>>(
        name: 'compositionUnderlineColor',
        defaultValue: StateValue.constant(Color(0xFF336699)),
        affectsPaint: true,
      );

  /// The room around the document inside the control.
  ///
  /// The room lets the text of the document breathe: the text stands away
  /// from the edges of the control, and the scroll bar of the control stands
  /// at the edge of the control itself.
  static const paddingProperty = DuiProperty<TextView, EdgeInsets>(
    name: 'padding',
    defaultValue: EdgeInsets.zero,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The thickness of the vertical scroll bar of the control.
  static const double scrollBarThickness = ScrollBar.defaultThickness;

  /// The distance the wheel scrolls the document.
  static const double wheelScrollDistance = 48.0;

  /// The space between the blocks of the document.
  static const double blockSpacing = 6.0;

  /// The space after a heading.
  static const double headingSpacing = 8.0;

  /// The indent of a quote and of an item of a list.
  static const double blockIndent = 16.0;

  /// The width of the box of an object that does not say how wide it is.
  static const double defaultEmbedWidth = 160.0;

  /// The height of the box of an object that does not say how high it is.
  static const double defaultEmbedHeight = 90.0;

  /// Smallest width the control reports so an empty document stays visible.
  static const double _minimumWidth = 80;

  /// Smallest height the control reports so an empty document stays visible.
  static const double _minimumHeight = 60;

  static const _headlessFactory = HeadlessTextLayoutFactory();

  late final TemplatePart _contentPart;
  late final ScrollBar _scrollBar;
  late final TextLineLayouts _lines;
  final Map<String, UIElement> _embedWidgets = <String, UIElement>{};
  Document _document;
  bool _readOnly;
  TextEmbedBuilder? _embedBuilder;
  TextEmbedPainter? _embedPainter;
  SyntaxRegistry _syntaxRegistry = SyntaxRegistry();
  double _contentHeight = 0;
  double _verticalOffset = 0;
  double _layoutWidth = double.infinity;
  double _linesViewport = 0;
  String? _layoutSignature;
  bool _areLinesStale = true;
  bool _followsCaret = true;
  bool _isScrollBarVisible = false;
  bool _isSyncingScrollBar = false;
  bool _isSelecting = false;
  String _compositionText = '';
  TextSelection? _compositionSelection;

  /// The document that the control shows.
  Document get document => _document;

  set document(Document value) {
    if (identical(_document, value)) return;
    _document.removePropertyListener(_documentChanged);
    _document = value;
    _document.addPropertyListener(_documentChanged);
    _areLinesStale = true;
    invalidateMeasure();
    invalidatePaint();
  }

  /// The size of the font of the text.
  double get fontSize => getValue(fontSizeProperty);
  set fontSize(double value) => setValue(fontSizeProperty, value);

  /// The family of the font of the text.
  String? get fontFamily => getValue(fontFamilyProperty);
  set fontFamily(String? value) => setValue(fontFamilyProperty, value);

  /// The color of the text.
  StateValue<Color> get color => getValue(colorProperty);
  set color(StateValue<Color> value) => setValue(colorProperty, value);

  /// The background of the control.
  StateValue<Color> get background => getValue(backgroundProperty);
  set background(StateValue<Color> value) =>
      setValue(backgroundProperty, value);

  /// The color of the selected text.
  StateValue<Color> get selectionColor => getValue(selectionColorProperty);
  set selectionColor(StateValue<Color> value) =>
      setValue(selectionColorProperty, value);

  /// The color of the caret.
  StateValue<Color> get caretColor => getValue(caretColorProperty);
  set caretColor(StateValue<Color> value) =>
      setValue(caretColorProperty, value);

  /// The color of the text that the input method composes.
  StateValue<Color> get compositionColor => getValue(compositionColorProperty);
  set compositionColor(StateValue<Color> value) =>
      setValue(compositionColorProperty, value);

  /// The color of the underline under the composed text.
  StateValue<Color> get compositionUnderlineColor =>
      getValue(compositionUnderlineColorProperty);
  set compositionUnderlineColor(StateValue<Color> value) =>
      setValue(compositionUnderlineColorProperty, value);

  /// The room around the document inside the control.
  EdgeInsets get padding => getValue(paddingProperty);
  set padding(EdgeInsets value) => setValue(paddingProperty, value);

  /// Whether the document may be changed.
  bool get readOnly => _readOnly;
  set readOnly(bool value) {
    if (_readOnly == value) return;
    _readOnly = value;
    invalidatePaint();
  }

  /// The buffer of the document.
  TextBuffer get buffer => _document.buffer;

  /// The chosen part of the text.
  TextSelection get selection => _document.selection;

  /// The place of the caret in the text.
  int get caretOffset => _document.caretOffset;

  /// The text that the input method composes right now.
  String get compositionText => _compositionText;

  /// The range that the input method composes right now.
  TextSelection? get compositionSelection => _compositionSelection;

  /// Whether the input method composes a text right now.
  bool get hasComposition => _compositionText.isNotEmpty;

  /// The height of the document inside the control.
  double get contentHeight => _contentHeight;

  /// The offset of the vertical scroll of the document.
  double get verticalOffset => _verticalOffset;
  set verticalOffset(double value) => scrollTo(value);

  /// Whether the vertical scroll bar is shown.
  bool get isScrollBarVisible => _isScrollBarVisible;

  /// The vertical scroll bar of the control.
  ScrollBar get verticalScrollBar => _scrollBar;

  /// The part of the control that holds the document.
  UIElement get contentPart => _contentPart;

  /// Adds the bold to the chosen text, or takes it away.
  void toggleBold() => _toggleTag(Document.strongTag);

  /// Adds the slanting to the chosen text, or takes it away.
  void toggleItalic() => _toggleTag(Document.emphasisTag);

  /// Adds the underline to the chosen text, or takes it away.
  void toggleUnderline() => _toggleTag(Document.underlineTag);

  /// Adds the strike through to the chosen text, or takes it away.
  void toggleStrikethrough() => _toggleTag(Document.strikeTag);

  /// Adds the monospaced font to the chosen text, or takes it away.
  void toggleCode() => _toggleTag(Document.codeTag);

  /// Makes the chosen block a heading of the level.
  ///
  /// The level of zero makes the block a paragraph again.
  void setHeadingLevel(int level) {
    if (_readOnly) return;
    _document.setHeadingLevel(level);
  }

  /// Makes the chosen block a quote, or a paragraph when it is a quote.
  void toggleQuote() {
    if (_readOnly) return;
    _document.toggleQuote();
  }

  /// Makes the chosen block an item of a list of dots.
  void toggleBulletList() {
    if (_readOnly) return;
    _document.toggleList();
  }

  /// Makes the chosen block an item of a list that counts.
  void toggleOrderedList() {
    if (_readOnly) return;
    _document.toggleList(ordered: true);
  }

  /// Takes the markup away from the chosen text.
  void removeMarkup() {
    if (_readOnly) return;
    _document.removeMarkup();
  }

  /// Puts the chosen text into the clipboard.
  ///
  /// The method returns whether the text went into the clipboard: a caret
  /// without a choice has nothing to copy.
  bool copySelection() => _copySelection();

  /// Takes the chosen text into the clipboard and away from the document.
  ///
  /// The method returns whether the text was taken: a caret without a choice
  /// has nothing to cut.
  bool cutSelection() => _cutSelection();

  /// Puts the text of the clipboard into the document.
  ///
  /// The method returns whether the text came into the document: the
  /// clipboard may be empty, and a document that may not be changed keeps its
  /// text.
  bool paste() => _paste();

  /// Whether the chosen text is bold.
  bool get isBold => _document.isTagActive(Document.strongTag);

  /// Whether the chosen text is slanted.
  bool get isItalic => _document.isTagActive(Document.emphasisTag);

  /// Whether the chosen text is underlined.
  bool get isUnderlined => _document.isTagActive(Document.underlineTag);

  /// Whether the chosen text is struck through.
  bool get isStrikethrough => _document.isTagActive(Document.strikeTag);

  /// Whether the chosen text is monospaced.
  bool get isCode => _document.isTagActive(Document.codeTag);

  /// Whether the chosen block is a quote.
  bool get isQuote => _document.currentBlockType == BlockTypes.quote;

  /// Whether the chosen block is an item of a list of dots.
  bool get isBulletList =>
      _document.currentBlockType == BlockTypes.listItem &&
      _document.currentBlockAttributes['ordered'] != true;

  /// Whether the chosen block is an item of a list that counts.
  bool get isOrderedList =>
      _document.currentBlockType == BlockTypes.listItem &&
      _document.currentBlockAttributes['ordered'] == true;

  /// The level of the heading that holds the chosen text.
  ///
  /// The level is zero when the chosen text is not a heading.
  int get headingLevel => _document.currentHeadingLevel;

  /// The maker of the widget of an object of the document.
  ///
  /// The control asks for the widget of an object when the object shows up for
  /// the first time. The widget of an object stays with the control until the
  /// object is gone from the document.
  TextEmbedBuilder? get embedBuilder => _embedBuilder;

  set embedBuilder(TextEmbedBuilder? value) {
    if (identical(_embedBuilder, value)) return;
    _embedBuilder = value;
    _releaseEmbedWidgets();
    invalidatePaint();
  }

  /// The painter of an object of the document.
  ///
  /// The painter draws the object in the box that the object takes in the
  /// text. The painter and the maker of the widget both work: the painter
  /// draws first, and the widget of the object stands on top of the drawing.
  TextEmbedPainter? get embedPainter => _embedPainter;

  set embedPainter(TextEmbedPainter? value) {
    if (identical(_embedPainter, value)) return;
    _embedPainter = value;
    invalidatePaint();
  }

  /// The highlighters of the program.
  ///
  /// The registry holds the highlighters by the name of their language, and
  /// the control asks it for the highlighter of the language of a block of
  /// code. The highlight is a derived layer: it never reaches the file of the
  /// document and never goes to the stack of the undo.
  SyntaxRegistry get syntaxRegistry => _syntaxRegistry;

  set syntaxRegistry(SyntaxRegistry value) {
    if (identical(_syntaxRegistry, value)) return;
    _syntaxRegistry = value;
    invalidateMeasure();
    invalidatePaint();
  }

  /// The object that stands at the place of the caret.
  ///
  /// The object is null when the caret does not stand on an object. The caret
  /// that stands right after an object keeps the object chosen, so the object
  /// that was just put into the text is chosen right away.
  TextEmbed? get selectedEmbed {
    final offset = _document.caretOffset;
    return _document.embedAt(offset) ?? _document.embedAt(offset - 1);
  }

  /// The box that the object takes on the screen.
  ///
  /// The box is null when the object is not on the screen: an object that is
  /// not in the document or an object that is scrolled out of the view has no
  /// box.
  Rect? embedRect(String id) {
    for (final entry in _embedBoxes()) {
      if (entry.$1.id == id) return entry.$2;
    }
    return null;
  }

  /// Puts an object into the document at the place of the caret.
  ///
  /// The object takes a sign in the text, and the sign keeps the offsets of
  /// the text and of the ranges true. The width and the height are the size
  /// of the box that the object takes in the text. The method returns the
  /// name of the object, and an empty name when the document is read only.
  String insertEmbed({
    required String type,
    double? width,
    double? height,
    Map<String, Object?>? attributes,
  }) {
    if (_readOnly) return '';
    final values = <String, Object?>{
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      ...?attributes,
    };
    return _document.insertEmbedAt(
      _document.buffer.caretOffset,
      type: type,
      attributes: values,
    );
  }

  /// Takes the object out of the document.
  ///
  /// The sign of the object goes out of the text with the object. The method
  /// returns whether an object was taken out.
  bool removeEmbed(String id) {
    if (_readOnly) return false;
    final embed = _document.embedById(id);
    if (embed == null) return false;
    _document.removeEmbedAt(id);
    invalidatePaint();
    return true;
  }

  /// The width of the box that the object takes in the text.
  double embedWidth(TextEmbed embed) {
    final value = embed.attributes['width'];
    if (value is num && value.isFinite && value > 0) return value.toDouble();
    return defaultEmbedWidth;
  }

  /// The height of the box that the object takes in the text.
  double embedHeight(TextEmbed embed) {
    final value = embed.attributes['height'];
    if (value is num && value.isFinite && value > 0) return value.toDouble();
    return defaultEmbedHeight;
  }

  /// Adds the tag to the chosen text, or takes it away.
  void _toggleTag(String name) {
    if (_readOnly) return;
    _document.toggleTag(name);
  }

  @override
  ControlTemplate<TextView>? get template =>
      super.template as ControlTemplate<TextView>?;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.textBox;

  @override
  String get semanticsValue => _document.text;

  @override
  SemanticsState get semanticsState => SemanticsState(
    focused: isFocused,
    disabled: !isEnabled,
    editable: isEnabled && !_readOnly,
  );

  @override
  (int, int)? get semanticsSelection =>
      (_document.selection.start, _document.selection.end);

  @override
  bool get handlesPointerPress => true;

  @override
  UIElement? hitTestContentCore(Point position) {
    // The scroll bar stands above the text, so it takes the pointer first:
    // the thumb of the bar is dragged with it.
    final bar = _scrollBar.hitTest(position);
    if (bar != null) return bar;
    return _embedWidgetAt(position);
  }

  @override
  UIElement? hitTestPart(UIElement part, Point position) {
    // The scroll bar takes the pointer itself, so the control answers with
    // nothing and the bar stays the target of the press.
    if (identical(part, _scrollBar)) return null;
    if (!identical(part, _contentPart)) return null;
    return _embedWidgetAt(position);
  }

  /// The widget of the object that stands under the place.
  ///
  /// The widget of an object takes the pointer, so a program hears the click
  /// on its own object before the control hears it.
  UIElement? _embedWidgetAt(Point position) {
    if (_embedWidgets.isEmpty) return null;
    for (final entry in _embedBoxes()) {
      if (!entry.$2.contains(position)) continue;
      return _embedWidgets[entry.$1.id];
    }
    return null;
  }

  /// The objects of the document with their boxes on the screen.
  ///
  /// An object that stands in a line that was not laid out has no box: the
  /// line is not on the screen.
  List<(TextEmbed, Rect)> _embedBoxes() {
    final result = <(TextEmbed, Rect)>[];
    if (_document.embeds.isEmpty) return result;
    final area = _contentPart.bounds;
    for (final line in _lines.measuredLines) {
      final embeds = _embedsFor(_lines.startOf(line), _lines.endOf(line));
      if (embeds.isEmpty) continue;
      final boxes = _lines.layoutOf(line).placeholderRects();
      for (
        var index = 0;
        index < embeds.length && index < boxes.length;
        index++
      ) {
        final box = boxes[index];
        result.add((
          embeds[index],
          Rect.fromLTWH(
            area.left + _indentFor(_lines.blockOf(line)) + box.left,
            area.top + _lines.topOf(line) - _verticalOffset + box.top,
            box.width,
            box.height,
          ),
        ));
      }
    }
    return result;
  }

  /// Scrolls the document to the given offset.
  bool scrollTo(double offset) {
    final next = offset.clamp(0.0, _maximumOffset).toDouble();
    if (next == _verticalOffset) return false;
    _verticalOffset = next;
    // The scroll takes the lines that come into the viewport, so they are
    // laid out again.
    _followsCaret = false;
    _layoutLinesOfViewport();
    invalidatePaint();
    _syncScrollBar();
    return true;
  }

  /// Lays the lines that the viewport shows out for the offset of the scroll.
  ///
  /// The scroll moves the text and does not move the control, so the layout
  /// of the window stays as it is: only the lines that the viewport shows are
  /// laid out again and only the text of the viewport is painted again. A
  /// scroll of a long document costs the work of the text that it shows and
  /// not the work of the whole window.
  void _layoutLinesOfViewport() {
    final viewport = _viewportHeight;
    if (viewport <= 0) return;
    _updateLines(_layoutWidth, viewport);
    // The lines that were laid out may have another height than the estimate
    // told, so the scroll bar of the control may come or go.
    final visible = _contentHeight > viewport;
    if (visible == _isScrollBarVisible) return;
    _isScrollBarVisible = visible;
    invalidateMeasure();
    invalidateArrange();
  }

  /// Scrolls the document by the given distance.
  bool scrollBy(double distance) => scrollTo(_verticalOffset + distance);

  double get _maximumOffset =>
      math.max(0.0, _contentHeight - _viewportHeight).toDouble();

  double get _viewportHeight => _contentPart.bounds.height;

  @override
  void onMounted() {
    invalidateMeasure();
    if (isFocused) window?.startTextInput(this);
  }

  @override
  void onUnmounted() {
    _cancelPointerSelection();
    _clearComposition();
    if (isFocused) window?.stopTextInput(this);
    _releaseLayouts();
  }

  @override
  void onFocusChanged(bool value) {
    if (value) {
      window?.startTextInput(this);
      _syncTextInputArea();
    } else {
      _cancelPointerSelection();
      _clearComposition();
      window?.stopTextInput(this);
    }
    invalidatePaint();
  }

  @override
  void onTextInputActivated() => _syncTextInputArea();

  @override
  void onDisposed() {
    _document.removePropertyListener(_documentChanged);
    _releaseEmbedWidgets();
    _releaseLayouts();
  }

  void _releaseLayouts() {
    _lines.releaseLayouts();
  }

  void _documentChanged(PropertyChangedEvent event) {
    final property = event.property;
    if (hasComposition &&
        (property == Document.textProperty ||
            property == Document.blocksProperty ||
            property == Document.rangesProperty ||
            property == Document.embedsProperty ||
            property == Document.selectionProperty)) {
      // The document changed under the composed text, so the places that the
      // composition was made for are gone with it.
      _clearComposition();
    }
    if (property == Document.textProperty ||
        property == Document.blocksProperty ||
        property == Document.rangesProperty ||
        property == Document.embedsProperty ||
        property == Document.tagsProperty) {
      // The text, the blocks, the look of the pieces and the objects move the
      // lines of the text, so the lines are built again and laid out again.
      _areLinesStale = true;
    }
    if (property == Document.selectionProperty ||
        property == Document.textProperty) {
      // The caret moved, so the scroll follows it again.
      _followsCaret = true;
    }
    _syncEmbedWidgets();
    invalidateMeasure();
    invalidatePaint();
  }

  @override
  Size measurePart(UIElement part, Size availableSize) {
    if (!identical(part, _contentPart)) {
      return super.measurePart(part, availableSize);
    }
    final viewport = _viewportHeightFor(availableSize);
    var size = Size.zero;
    for (var pass = 0; pass < 4; pass++) {
      final inset = padding;
      final width = math
          .max(
            0.0,
            availableSize.width -
                (_isScrollBarVisible ? scrollBarThickness : 0) -
                inset.left -
                inset.right,
          )
          .toDouble();
      _updateLines(width, viewport);
      size = Size(width, _contentHeight);
      final visible = _contentHeight > viewport;
      if (visible == _isScrollBarVisible) break;
      _isScrollBarVisible = visible;
    }
    return size;
  }

  @override
  SizeRequest measureRequest(Size availableSize) {
    final size = measureCore(availableSize);
    return SizeRequest(
      minimum: const Size(_minimumWidth, _minimumHeight),
      natural: _naturalSize(size, availableSize),
    );
  }

  /// The size the control asks for.
  ///
  /// The document scrolls inside the control, so the control does not ask for
  /// the room of the whole document: the height of the text stays in the
  /// extent of the scroll. A panel that measures its children without a height
  /// gives no room at all, and the control asks then for the least room it
  /// may have.
  Size _naturalSize(Size size, Size availableSize) {
    if (availableSize.height.isFinite) return size;
    return Size(size.width, _minimumHeight);
  }

  /// The height the document is shown in.
  ///
  /// A panel that measures its children without a height gives no room, so the
  /// control takes the room it had the last time, and the least room it may
  /// have when it had none.
  double _viewportHeightFor(Size availableSize) {
    if (availableSize.height.isFinite) {
      return math.max(0, availableSize.height);
    }
    final viewport = _viewportHeight;
    return viewport > 0 ? viewport : _minimumHeight;
  }

  @override
  Rect partRect(UIElement part, Rect contentRect) {
    if (identical(part, _scrollBar)) {
      if (!_isScrollBarVisible) return Rect.zero;
      return Rect.fromLTWH(
        isRightToLeft
            ? contentRect.left
            : contentRect.right - scrollBarThickness,
        contentRect.top,
        scrollBarThickness,
        contentRect.height,
      );
    }
    final rect = super.partRect(part, contentRect);
    if (!identical(part, _contentPart)) return rect;
    // The document keeps away from the edges of the control by the room of
    // its padding, and the scroll bar of the control stands at the edge of
    // the control itself, so the room of the padding is measured from the
    // scroll bar and not from the edge of the control.
    final inset = padding;
    var left = rect.left + inset.left;
    var width = rect.width - inset.left - inset.right;
    if (_isScrollBarVisible) {
      width -= scrollBarThickness;
      if (isRightToLeft) left += scrollBarThickness;
    }
    return Rect.fromLTWH(
      left,
      rect.top + inset.top,
      math.max(0.0, width).toDouble(),
      math.max(0.0, rect.height - inset.top - inset.bottom).toDouble(),
    );
  }

  @override
  void arrangeCore(Rect finalRect) {
    super.arrangeCore(finalRect);
    final viewport = _viewportHeight;
    if (viewport > 0 && viewport != _linesViewport) {
      // The room of the document is known now, so the lines that it shows are
      // laid out.
      _updateLines(_layoutWidth, viewport);
    }
    // The room of the document is known now, so the scroll bar may come or go:
    // the document that does not fit into the control scrolls in it.
    final visible = _contentHeight > viewport;
    if (visible != _isScrollBarVisible) {
      _isScrollBarVisible = visible;
      invalidateMeasure();
      invalidateArrange();
    }
    _verticalOffset = _verticalOffset.clamp(0.0, _maximumOffset);
    if (_followsCaret) _scrollCaretIntoView();
    _syncScrollBar();
    _syncTextInputArea();
  }

  /// Scrolls the document so the caret stands inside the viewport.
  ///
  /// The scroll follows the caret as long as a person does not scroll the
  /// document away from it: the scroll of the wheel or of the bar stops
  /// following, and the next move of the caret starts it again.
  void _scrollCaretIntoView() {
    final viewport = _viewportHeight;
    if (viewport <= 0 || _lines.lineCount == 0) return;
    final offset = _displayCaret;
    final line = _lines.lineAtOffset(offset);
    if (line < 0) return;
    final layout = _lines.layoutOf(line);
    final start = _lines.startOf(line);
    final end = _lines.endOf(line);
    final caret = layout.caretRect((offset - start).clamp(0, end - start));
    final top = _lines.topOf(line) + caret.top;
    final height = caret.height > 0 ? caret.height : _lines.heightOf(line);
    var next = _verticalOffset;
    if (top < next) {
      next = top;
    } else if (top + height > next + viewport) {
      next = top + height - viewport;
    }
    next = next.clamp(0.0, _maximumOffset);
    if (next == _verticalOffset) return;
    _verticalOffset = next;
    invalidatePaint();
  }

  @override
  Size measureContentCore(Size availableSize) =>
      _contentPart.measure(availableSize);

  @override
  void renderContentCore(DrawingContext context) {
    context.drawRect(
      bounds,
      Paint(background.resolve(state) ?? const Color(0xFFFFFFFF)),
    );
  }

  @override
  void renderPart(UIElement part, DrawingContext context) {
    if (!identical(part, _contentPart)) {
      super.renderPart(part, context);
      return;
    }
    final area = _contentPart.bounds;
    context.pushClipRect(area);
    try {
      final selection = _document.selection;
      if (_lines.lineCount == 0) return;
      final selectionPaint = Paint(
        selectionColor.resolve(state) ?? const Color(0x5580CFFF),
      );
      final compositionPaint = Paint(
        compositionColor.resolve(state) ?? const Color(0x5599CCFF),
      );
      final compositionUnderlinePaint = Paint(
        compositionUnderlineColor.resolve(state) ?? const Color(0xFF336699),
      );
      final textPaint = Paint(color.resolve(state) ?? const Color(0xFF000000));
      // Only the lines that the viewport shows are drawn: the lines that
      // stand outside of it were never laid out.
      final first = _lines.lineAtY(_verticalOffset);
      final last = _lines.lineAtY(_verticalOffset + area.height);
      for (var line = first; line <= last; line++) {
        final layout = _lines.layoutOf(line);
        final block = _lines.blockOf(line);
        final start = _lines.startOf(line);
        final end = _lines.endOf(line);
        final origin = Point(
          area.left + _indentFor(block),
          area.top + _lines.topOf(line) - _verticalOffset,
        );
        if (!hasComposition && !selection.isCollapsed) {
          final from = math.max(selection.start, start) - start;
          final to = math.min(selection.end, end) - start;
          if (to > from) {
            for (final rect in layout.selectionRects(from, to)) {
              context.drawRect(
                _wholePixels(
                  Rect.fromLTWH(
                    origin.x + rect.left,
                    origin.y + rect.top,
                    rect.width,
                    rect.height,
                  ),
                ),
                selectionPaint,
              );
            }
          } else if (start == end &&
              selection.start <= start &&
              selection.end > start) {
            // A line without letters still shows that it is chosen.
            context.drawRect(
              Rect.fromLTWH(
                origin.x,
                origin.y,
                layout.width,
                _lines.heightOf(line),
              ),
              selectionPaint,
            );
          }
        }
        if (hasComposition) {
          final base = _compositionStart;
          final active =
              _compositionSelection ??
              TextSelection(
                baseOffset: 0,
                extentOffset: _compositionText.length,
              );
          final activeFrom = math.max(base + active.start, start) - start;
          final activeTo = math.min(base + active.end, end) - start;
          if (activeTo > activeFrom) {
            for (final rect in layout.selectionRects(activeFrom, activeTo)) {
              context.drawRect(
                Rect.fromLTWH(
                  origin.x + rect.left,
                  origin.y + rect.top,
                  rect.width,
                  rect.height,
                ),
                compositionPaint,
              );
            }
          }
          final wholeFrom = math.max(base, start) - start;
          final wholeTo = math.min(base + _compositionText.length, end) - start;
          if (wholeTo > wholeFrom) {
            for (final rect in layout.selectionRects(wholeFrom, wholeTo)) {
              context.drawRect(
                Rect.fromLTWH(
                  origin.x + rect.left,
                  origin.y + rect.bottom - 1,
                  rect.width,
                  2,
                ),
                compositionUnderlinePaint,
              );
            }
          }
        }
        layout.draw(context, origin, paint: textPaint);
        _renderEmbeds(context, line, origin);
      }

      if (isFocused && !hasComposition && selection.isCollapsed) {
        final offset = caretOffset;
        final line = _lines.lineAtOffset(offset);
        if (line >= 0) {
          final layout = _lines.layoutOf(line);
          final start = _lines.startOf(line);
          final end = _lines.endOf(line);
          final caret = layout.caretRect(
            (offset - start).clamp(0, end - start),
          );
          context.drawRect(
            Rect.fromLTWH(
              area.left + _indentFor(_lines.blockOf(line)) + caret.left,
              area.top + _lines.topOf(line) - _verticalOffset + caret.top,
              1,
              caret.height > 0 ? caret.height : _lines.heightOf(line),
            ),
            Paint(caretColor.resolve(state) ?? const Color(0xFF202020)),
          );
        }
      }
    } finally {
      context.popClip();
    }
  }

  /// Puts the edges of a rectangle on the pixels of the screen.
  ///
  /// A translucent rectangle whose edges stand between the pixels of the
  /// screen is blended by the raster of Skia, and that takes tens of times
  /// longer than the blend of a rectangle that covers whole pixels. The
  /// rectangles of the choice of the text come from the places of the glyphs,
  /// so their edges rarely fall on the pixels of the screen.
  Rect _wholePixels(Rect rect) {
    final scale = window?.displayScale ?? 1;
    if (scale <= 0) return rect;
    double snap(double value) => (value * scale).roundToDouble() / scale;
    final left = snap(rect.left);
    final top = snap(rect.top);
    final right = snap(rect.right);
    final bottom = snap(rect.bottom);
    if (right <= left || bottom <= top) return rect;
    return Rect.fromLTWH(left, top, right - left, bottom - top);
  }

  /// Draws the objects of the line.
  ///
  /// Every object takes a box in the line of the text, and the box is the
  /// place of the object on the screen. The painter of the program draws the
  /// object in the box, and the widget of the program stands on top of the
  /// drawing. An object that stands in more than one line draws its widget in
  /// the line that holds the start of it.
  void _renderEmbeds(DrawingContext context, int line, Point origin) {
    if (_document.embeds.isEmpty) return;
    final start = _lines.startOf(line);
    final end = _lines.endOf(line);
    final embeds = _embedsFor(start, end);
    if (embeds.isEmpty) return;
    final boxes = _lines.layoutOf(line).placeholderRects();
    final painter = _embedPainter;
    for (
      var index = 0;
      index < embeds.length && index < boxes.length;
      index++
    ) {
      final embed = embeds[index];
      final box = boxes[index];
      final rect = Rect.fromLTWH(
        origin.x + box.left,
        origin.y + box.top,
        box.width,
        box.height,
      );
      painter?.call(context, embed, rect);
      if (embed.start < start || embed.start >= end) continue;
      final widget = _widgetFor(embed);
      if (widget == null) continue;
      // The box of the object moves with the text when the document is
      // scrolled, so the widget is arranged right before it is drawn.
      widget
        ..arrange(rect)
        ..render(context);
    }
  }

  /// The widget of the object.
  ///
  /// The widget is made when the object shows up for the first time, and it
  /// stays with the control until the object is gone from the document.
  UIElement? _widgetFor(TextEmbed embed) {
    final existing = _embedWidgets[embed.id];
    if (existing != null) return existing;
    final builder = _embedBuilder;
    if (builder == null) return null;
    final widget = builder(embed);
    if (widget == null) return null;
    _embedWidgets[embed.id] = widget;
    widget
      ..attachToParent(this)
      ..mountTo(window);
    return widget;
  }

  /// Makes the widgets of the objects that have none yet.
  ///
  /// The widget of an object is made when the object shows up, so the program
  /// hears about the object as soon as it is in the document.
  void _ensureEmbedWidgets() {
    if (_embedBuilder == null || _document.embeds.isEmpty) return;
    for (final line in _lines.measuredLines) {
      for (final embed in _embedsFor(
        _lines.startOf(line),
        _lines.endOf(line),
      )) {
        if (_embedWidgets.containsKey(embed.id)) continue;
        _widgetFor(embed);
      }
    }
  }

  /// Releases the widgets of the objects that are gone from the document.
  void _syncEmbedWidgets() {
    if (_embedWidgets.isEmpty) return;
    final names = _document.embeds.map((embed) => embed.id).toSet();
    for (final name in List<String>.of(_embedWidgets.keys)) {
      if (names.contains(name)) continue;
      final widget = _embedWidgets.remove(name);
      if (widget == null) continue;
      widget
        ..attachToParent(null)
        ..mountTo(null);
      widget.dispose();
    }
  }

  /// Releases the widgets of all the objects.
  void _releaseEmbedWidgets() {
    for (final widget in _embedWidgets.values) {
      widget
        ..attachToParent(null)
        ..mountTo(null);
      widget.dispose();
    }
    _embedWidgets.clear();
  }

  @override
  Iterable<UIElement> get logicalChildren => [
    ...super.logicalChildren,
    ..._embedWidgets.values,
  ];

  /// The text that the control shows, with the composed text in it.
  ///
  /// The text that the input method composes is not a part of the document:
  /// the control shows it in the place of the choice, and the document keeps
  /// its text until the composition is committed.
  String get _displayText => hasComposition
      ? _document.text.replaceRange(
          _compositionStart,
          _compositionEnd,
          _compositionText,
        )
      : _document.text;

  /// The place where the composed text begins.
  int get _compositionStart => _document.selection.start;

  /// The place where the choice of the document ends.
  int get _compositionEnd => _document.selection.end;

  /// How much longer the text of the control is than the text of the document.
  int get _compositionShift =>
      _compositionText.length - (_compositionEnd - _compositionStart);

  /// The place of the caret in the text that the control shows.
  int get _displayCaret {
    if (!hasComposition) return _document.caretOffset;
    final active = _compositionSelection;
    return _compositionStart +
        (active == null ? _compositionText.length : active.end);
  }

  /// The place of the text of the document in the text that the control shows.
  int _toDisplay(int offset) {
    if (!hasComposition) return offset;
    if (offset <= _compositionStart) return offset;
    if (offset >= _compositionEnd) return offset + _compositionShift;
    return _compositionStart + _compositionText.length;
  }

  /// The place of the text of the control in the text of the document.
  int _toDocument(int offset) {
    if (!hasComposition) return offset;
    final end = _compositionStart + _compositionText.length;
    if (offset <= _compositionStart) return offset;
    if (offset >= end) return offset - _compositionShift;
    return _compositionStart;
  }

  /// The block that holds the place where the composed text stands.
  DocumentBlock? get _compositionBlock {
    for (final block in _document.blocks) {
      if (_compositionStart >= block.start && _compositionStart <= block.end) {
        return block;
      }
    }
    return null;
  }

  /// The blocks of the text that the control shows.
  ///
  /// The composed text belongs to the block that holds the place where it
  /// stands, a block that the choice covers goes away with the text of the
  /// choice, and a block that stands behind the choice moves with it.
  List<DocumentBlock> get _displayBlocks {
    final blocks = _document.blocks;
    if (!hasComposition) return blocks;
    final owner = _compositionBlock;
    final result = <DocumentBlock>[];
    for (final block in blocks) {
      if (identical(block, owner)) {
        final end = block.end >= _compositionEnd
            ? block.end + _compositionShift
            : _compositionStart + _compositionText.length;
        result.add(_blockAt(block, block.start, end));
        continue;
      }
      if (block.start >= _compositionStart && block.end <= _compositionEnd) {
        // The choice took the whole text of the block.
        continue;
      }
      final start = _toDisplay(block.start);
      final end = math.max(start, _toDisplay(block.end));
      if (start == block.start && end == block.end) {
        result.add(block);
        continue;
      }
      result.add(_blockAt(block, start, end));
    }
    return result;
  }

  /// A block of the document in another place of the text.
  DocumentBlock _blockAt(DocumentBlock block, int start, int end) =>
      DocumentBlock(
        type: block.type,
        start: start,
        end: end,
        attributes: block.attributes,
        children: block.children,
      );

  /// The ranges of the document in the places of the text that the control
  /// shows.
  ///
  /// The composed text is not a part of the document, so the ranges that stand
  /// behind it move with it, and a range that covers the choice covers the
  /// composed text too.
  List<TextStyleRange> get _displayRanges {
    final ranges = _document.ranges;
    if (!hasComposition) return ranges;
    final result = <TextStyleRange>[];
    for (final range in ranges) {
      final start = _toDisplay(range.start);
      final end = _toDisplay(range.end);
      if (end <= start) continue;
      result.add(
        TextStyleRange(
          start: start,
          end: end,
          tag: range.tag,
          style: range.style,
        ),
      );
    }
    return result;
  }

  /// The objects of the document in the places of the text that the control
  /// shows.
  ///
  /// An object that the choice covers is not shown while a text is composed in
  /// its place.
  List<TextEmbed> get _displayEmbeds {
    final embeds = _document.embeds;
    if (!hasComposition) return embeds;
    final result = <TextEmbed>[];
    for (final embed in embeds) {
      if (embed.start >= _compositionStart &&
          embed.end <= _compositionEnd &&
          embed.end > embed.start) {
        continue;
      }
      final start = _toDisplay(embed.start);
      final end = _toDisplay(embed.end);
      if (end <= start) continue;
      if (start == embed.start && end == embed.end) {
        result.add(embed);
        continue;
      }
      result.add(
        TextEmbed(
          id: embed.id,
          type: embed.type,
          start: start,
          end: end,
          attributes: embed.attributes,
        ),
      );
    }
    return result;
  }

  /// Lays the lines of the document out.
  ///
  /// The lines that the viewport shows are laid out, and the lines that it
  /// does not show take the height that the lines that were laid out tell, so
  /// a long document costs the work of the lines on the screen and not the
  /// work of the whole text.
  void _updateLines(double width, double viewportHeight) {
    if (_areLinesStale) {
      _lines.rebuild(_displayText, _displayBlocks);
      _areLinesStale = false;
    }
    final signature =
        '$width|${window?.displayScale ?? 1}|'
        '${flowDirection.name}|$fontSize|$fontFamily';
    if (_layoutSignature != signature) {
      _layoutSignature = signature;
      _layoutWidth = width;
      _lines.releaseLayouts();
      _lines.forgetEstimates();
    }
    _linesViewport = viewportHeight;
    _verticalOffset = _lines.update(
      viewportHeight: viewportHeight,
      scrollOffset: _verticalOffset,
    );
    _contentHeight = _lines.contentHeight;
    _ensureEmbedWidgets();
  }

  /// The layout of the line of the text of the block.
  TextLayout _buildLine(DocumentBlock block, int start, int end) {
    final options = _optionsFor(block, start, end);
    // A control without a room for its text has no text.
    if (options.maxWidth.isNaN || options.maxWidth <= 0) {
      return const EmptyTextLayout();
    }
    final factory = window?.textLayoutFactory ?? _headlessFactory;
    return factory.create(options);
  }

  /// The options of the layout of the line.
  TextLayoutOptions _optionsFor(DocumentBlock block, int start, int end) {
    final text = _displayText;
    final from = start.clamp(0, text.length);
    final to = end.clamp(from, text.length);
    final line = text.substring(from, to);
    return TextLayoutOptions(
      // A line without letters still takes the height of a line, so an empty
      // line is laid out with a space that is never drawn. The places of the
      // caret and of the choice are the places of the line itself.
      text: line.isEmpty ? ' ' : line,
      fontSize: _fontSizeFor(block),
      fontFamily: _fontFamilyFor(block),
      maxWidth: _layoutWidth,
      scale: window?.displayScale ?? 1,
      direction: flowDirection,
      spans: _spansFor(block, from, to),
      placeholders: _placeholdersFor(from, to),
    );
  }

  /// The name of the look of the lines of the block.
  String _lookOf(DocumentBlock block) =>
      '${_fontSizeFor(block)}|${_fontFamilyFor(block)}';

  /// The height of a line of the block before a line of that look was laid
  /// out.
  double _fallbackHeightOf(DocumentBlock block) => _fontSizeFor(block) * 1.36;

  /// The objects that stand inside the range of the text.
  List<TextEmbed> _embedsFor(int start, int end) {
    if (_document.embeds.isEmpty) return const [];
    final embeds = <TextEmbed>[];
    for (final embed in _displayEmbeds) {
      if (embed.end <= start || embed.start >= end) continue;
      embeds.add(embed);
    }
    return embeds;
  }

  /// The places of the range that hold an object.
  ///
  /// Every object of the line takes a box of its own size, and the letters
  /// that stand for the object are not drawn.
  List<TextLayoutPlaceholder> _placeholdersFor(int start, int end) {
    if (_document.embeds.isEmpty) return const [];
    final placeholders = <TextLayoutPlaceholder>[];
    for (final embed in _embedsFor(start, end)) {
      final from = math.max(embed.start, start) - start;
      final to = math.min(embed.end, end) - start;
      if (to <= from) continue;
      placeholders.add(
        TextLayoutPlaceholder(
          start: from,
          end: to,
          width: embedWidth(embed),
          height: embedHeight(embed),
        ),
      );
    }
    return placeholders;
  }

  /// The spans of the block.
  ///
  /// The spans do not lie on top of each other: the look of every piece of
  /// the text is resolved first, and the pieces that have a look of their own
  /// become the spans of the layout. The parts of the text between the spans
  /// take the look of the text itself.
  List<TextLayoutSpan> _spansFor(DocumentBlock block, int start, int end) {
    final ranges = _rangesFor(start, end);
    final syntax = _syntaxFor(block, start, end);
    if (ranges.isEmpty && syntax.isEmpty) return const [];
    // The highlight of the syntax is the base, the look of the tags comes on
    // top of it, and the look that the ranges carry by themselves comes on top
    // of that, so the look of a piece of text does not depend on the order in
    // which the ranges were made.
    final effective = <TextStyleRange>[
      ...syntax,
      ...ranges.where((range) => range.tag != null),
      ...ranges.where((range) => range.tag == null),
    ];
    return layoutSpansOf(effective, start, end, styleOf: _styleOfRange);
  }

  /// The ranges of the document that fall inside the range of the text.
  List<TextStyleRange> _rangesFor(int start, int end) {
    if (_document.ranges.isEmpty) return const [];
    final ranges = <TextStyleRange>[];
    for (final range in _displayRanges) {
      if (range.end <= start || range.start >= end) continue;
      ranges.add(range);
    }
    return ranges;
  }

  /// The ranges of the highlight of the syntax of the block.
  ///
  /// The highlight is a derived layer: it is computed from the text of the
  /// block and thrown away, and it never reaches the file of the document.
  List<TextStyleRange> _syntaxFor(DocumentBlock block, int start, int end) {
    if (block.type != BlockTypes.code) return const [];
    final language = block.attributes['language'];
    if (language is! String) return const [];
    final highlighter = _syntaxRegistry.lookup(language);
    if (highlighter == null) return const [];
    final text = _displayText.substring(start, end);
    final ranges = <TextStyleRange>[];
    for (final range in highlighter.highlight(text)) {
      final from = start + range.start;
      final to = start + range.end;
      if (to <= from) continue;
      ranges.add(TextStyleRange(start: from, end: to, style: range.style));
    }
    return ranges;
  }

  /// The look of a range of the document.
  ///
  /// A range that names a tag takes the look of the tag, and a range that
  /// carries a look of its own keeps it.
  TextStyle _styleOfRange(TextStyleRange range) {
    final name = range.tag;
    if (name == null) return range.style;
    return _document.tagTable.lookup(name)?.style ?? range.style;
  }

  /// The size of the font of the block.
  double _fontSizeFor(DocumentBlock block) {
    if (block.type == BlockTypes.heading) {
      final level = block.attributes['level'];
      final depth = level is int ? level.clamp(1, 6) : 1;
      return fontSize * (1.6 - (depth - 1) * 0.15);
    }
    if (block.type == BlockTypes.code) return fontSize * 0.95;
    return fontSize;
  }

  /// The family of the font of the block.
  String? _fontFamilyFor(DocumentBlock block) {
    if (block.type == BlockTypes.code) return 'monospace';
    return fontFamily;
  }

  /// The indent of the block.
  double _indentFor(DocumentBlock block) {
    if (block.type == BlockTypes.quote) return blockIndent;
    if (block.type == BlockTypes.listItem) return blockIndent;
    return 0;
  }

  /// The space after the block.
  double _spacingAfter(DocumentBlock block) {
    if (block.type == BlockTypes.heading) return headingSpacing;
    return blockSpacing;
  }

  /// The place of the text under the point.
  int _offsetAt(Point position) {
    final area = _contentPart.bounds;
    final y = position.y - area.top + _verticalOffset;
    final line = _lines.lineAtY(y);
    if (line < 0) return 0;
    final layout = _lines.layoutOf(line);
    final local = Point(
      position.x - area.left - _indentFor(_lines.blockOf(line)),
      y - _lines.topOf(line),
    );
    final hit = layout.hitTest(local);
    final start = _lines.startOf(line);
    final end = _lines.endOf(line);
    return _toDocument((start + hit.offset).clamp(start, end));
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled || args.button != PointerButton.primary) return;
    // The press on the scroll bar belongs to the bar: the bar drags its thumb
    // and takes the pointer, so the text keeps its caret and its selection.
    if (_comesFromScrollBar(args.originalSource)) return;
    _clearComposition();
    focus();
    _document.buffer.moveCaret(_offsetAt(args.position));
    _isSelecting = true;
    capturePointer();
    args.handled = true;
  }

  /// Whether the event came from the scroll bar of the control.
  bool _comesFromScrollBar(Object? source) {
    UIElement? current = source is UIElement ? source : null;
    while (current != null) {
      if (identical(current, _scrollBar)) return true;
      current = current.logicalParent;
    }
    return false;
  }

  void _pointerMove(Object sender, PointerEventArgs args) {
    if (!_isSelecting) return;
    _document.buffer.moveCaret(_offsetAt(args.position), extendSelection: true);
    args.handled = true;
  }

  void _pointerUp(Object sender, PointerEventArgs args) {
    if (!_isSelecting || args.button != PointerButton.primary) return;
    _document.buffer.moveCaret(_offsetAt(args.position), extendSelection: true);
    _cancelPointerSelection();
    args.handled = true;
  }

  void _cancelPointerSelection() {
    if (!_isSelecting) return;
    _isSelecting = false;
    window?.releasePointer(this);
  }

  void _textInput(Object sender, TextInputEventArgs args) {
    if (_readOnly) return;
    _clearComposition();
    _document.buffer.insertText(args.text);
    args.handled = true;
  }

  void _textEditing(Object sender, TextEditingEventArgs args) {
    if (_readOnly) {
      _clearComposition();
      return;
    }
    TextSelection? selection;
    if (args.compositionStart >= 0 && args.compositionLength >= 0) {
      final start = args.compositionStart.clamp(0, args.text.length);
      final end = (args.compositionStart + args.compositionLength).clamp(
        start,
        args.text.length,
      );
      selection = TextSelection(baseOffset: start, extentOffset: end);
    }
    _setComposition(args.text, selection);
    args.handled = true;
  }

  /// Drops the composed text without putting it into the document.
  void _clearComposition() {
    if (_compositionText.isEmpty && _compositionSelection == null) return;
    _setComposition('', null);
  }

  void _setComposition(String text, TextSelection? selection) {
    final wasComposing = _compositionText.isNotEmpty;
    final textChanged = text != _compositionText;
    _compositionText = text;
    _compositionSelection = selection;
    if (textChanged && (wasComposing || text.isNotEmpty)) {
      // The text that the control shows changed, so its lines are built again.
      _areLinesStale = true;
      _followsCaret = true;
      invalidateMeasure();
      invalidateArrange();
    }
    invalidatePaint();
  }

  /// Tells the window where the caret stands, so the input method puts its
  /// window of candidates next to it.
  void _syncTextInputArea() {
    final host = window;
    if (host == null || !isFocused) return;
    final area = _contentPart.bounds;
    final offset = _displayCaret;
    final line = _lines.lineAtOffset(offset);
    if (line < 0) return;
    final layout = _lines.layoutOf(line);
    final start = _lines.startOf(line);
    final end = _lines.endOf(line);
    final caret = layout.caretRect((offset - start).clamp(0, end - start));
    final height = caret.height > 0 ? caret.height : _lines.heightOf(line);
    host.updateTextInputArea(
      this,
      Rect.fromLTWH(
        area.left,
        area.top + _lines.topOf(line) - _verticalOffset + caret.top,
        area.width.clamp(1.0, double.infinity),
        height.clamp(1.0, double.infinity),
      ),
      _indentFor(_lines.blockOf(line)) + caret.left,
    );
  }

  void _mouseWheel(Object sender, MouseWheelEventArgs args) {
    if (!isEnabled) return;
    // The wheel is a physical device: a positive delta means that the wheel
    // goes away from the user, so the text goes down.
    args.handled = scrollBy(-args.deltaY * wheelScrollDistance);
  }

  void _keyDown(Object sender, KeyEventArgs args) {
    if (hasComposition) {
      // The input method owns the keys while it composes: a key that commits
      // or changes the composed text must not reach the document.
      args.handled = true;
      return;
    }
    final shortcut = args.primaryShortcutPressed;
    switch (args.key) {
      case 'left':
        _moveCaret(-1, args.shiftPressed);
      case 'right':
        _moveCaret(1, args.shiftPressed);
      case 'up':
        _moveCaretVertically(-1, args.shiftPressed);
      case 'down':
        _moveCaretVertically(1, args.shiftPressed);
      case 'home':
        _moveCaretToLineStart(args.shiftPressed);
      case 'end':
        _moveCaretToLineEnd(args.shiftPressed);
      case 'backspace':
        if (!_readOnly) _document.buffer.deleteBackward();
      case 'delete':
        if (!_readOnly) _document.buffer.deleteForward();
      case 'enter':
        if (!_readOnly) _insertBreak();
      case 'a' when shortcut:
        _document.buffer.selectAll();
      case 'b' when shortcut:
        toggleBold();
      case 'i' when shortcut:
        toggleItalic();
      case 'u' when shortcut:
        toggleUnderline();
      case 'e' when shortcut:
        toggleCode();
      case 'x' when shortcut && args.shiftPressed:
        toggleStrikethrough();
      case 'x' when shortcut:
        _cutSelection();
      case '7' when shortcut && args.shiftPressed:
        toggleOrderedList();
      case '8' when shortcut && args.shiftPressed:
        toggleBulletList();
      case '1' when shortcut && args.altPressed:
        setHeadingLevel(1);
      case '2' when shortcut && args.altPressed:
        setHeadingLevel(2);
      case '3' when shortcut && args.altPressed:
        setHeadingLevel(3);
      case '4' when shortcut && args.altPressed:
        setHeadingLevel(4);
      case '5' when shortcut && args.altPressed:
        setHeadingLevel(5);
      case '6' when shortcut && args.altPressed:
        setHeadingLevel(6);
      case 'c' when shortcut:
        _copySelection();
      case 'v' when shortcut:
        _paste();
      case 'z' when shortcut && !args.shiftPressed:
        _document.undo();
      case 'z' when shortcut && args.shiftPressed:
        _document.redo();
      default:
        return;
    }
    args.handled = true;
  }

  /// Moves the caret to the left or to the right.
  void _moveCaret(int direction, bool extendSelection) {
    final buffer = _document.buffer;
    final text = _document.text;
    var offset = buffer.caretOffset;
    if (direction < 0) {
      if (offset == 0) {
        buffer.moveCaret(0, extendSelection: extendSelection);
        return;
      }
      offset -= 1;
      if (offset > 0 &&
          _isLowSurrogate(text.codeUnitAt(offset)) &&
          _isHighSurrogate(text.codeUnitAt(offset - 1))) {
        offset -= 1;
      }
    } else {
      if (offset >= text.length) {
        buffer.moveCaret(text.length, extendSelection: extendSelection);
        return;
      }
      offset += 1;
      if (offset < text.length &&
          _isHighSurrogate(text.codeUnitAt(offset - 1)) &&
          _isLowSurrogate(text.codeUnitAt(offset))) {
        offset += 1;
      }
    }
    buffer.moveCaret(offset, extendSelection: extendSelection);
  }

  /// Moves the caret to the line above or below.
  void _moveCaretVertically(int direction, bool extendSelection) {
    final offset = _document.caretOffset;
    final line = _lines.lineAtOffset(offset);
    if (line < 0) return;
    final layout = _lines.layoutOf(line);
    final start = _lines.startOf(line);
    final end = _lines.endOf(line);
    final caret = layout.caretRect((offset - start).clamp(0, end - start));
    final lineHeight = caret.height > 0 ? caret.height : _lines.heightOf(line);
    final targetY = _lines.topOf(line) + caret.top + direction * lineHeight;
    final target = _lines.lineAtY(targetY);
    if (target < 0) return;
    final hit = _lines
        .layoutOf(target)
        .hitTest(Point(caret.left, targetY - _lines.topOf(target)));
    final targetStart = _lines.startOf(target);
    final targetEnd = _lines.endOf(target);
    _document.buffer.moveCaret(
      (targetStart + hit.offset).clamp(targetStart, targetEnd),
      extendSelection: extendSelection,
    );
  }

  /// Moves the caret to the start of the line.
  void _moveCaretToLineStart(bool extendSelection) {
    final text = _document.text;
    final offset = _document.caretOffset;
    final index = text.lastIndexOf('\n', offset - 1);
    _document.buffer.moveCaret(
      index < 0 ? 0 : index + 1,
      extendSelection: extendSelection,
    );
  }

  /// Moves the caret to the end of the line.
  void _moveCaretToLineEnd(bool extendSelection) {
    final text = _document.text;
    final offset = _document.caretOffset;
    final index = text.indexOf('\n', offset);
    _document.buffer.moveCaret(
      index < 0 ? text.length : index,
      extendSelection: extendSelection,
    );
  }

  /// Starts a new line and splits the block of the caret.
  void _insertBreak() {
    final buffer = _document.buffer;
    final offset = buffer.caretOffset;
    final block = _document.blockAt(offset);
    buffer.insertText('\n');
    if (block == null) return;
    _document.splitBlock(block, offset, secondStart: offset + 1);
  }

  /// Puts the chosen text into the clipboard.
  bool _copySelection() {
    if (_document.selection.isCollapsed) return false;
    return window?.writeClipboardText(_document.buffer.selectedText) ?? false;
  }

  /// Takes the chosen text into the clipboard and away from the document.
  bool _cutSelection() {
    if (_document.selection.isCollapsed) return false;
    if (!_copySelection()) return false;
    _document.buffer.replaceSelection('', mergeable: false);
    return true;
  }

  /// Puts the text of the clipboard into the document.
  bool _paste() {
    if (_readOnly) return false;
    final value = window?.readClipboardText();
    if (value == null || value.isEmpty) return false;
    _document.buffer.replaceSelection(value, mergeable: false);
    return true;
  }

  void _syncScrollBar() {
    _isSyncingScrollBar = true;
    try {
      _scrollBar
        ..minimum = 0
        ..maximum = _maximumOffset
        ..value = _verticalOffset
        ..viewportSize = _viewportHeight
        ..thickness = scrollBarThickness
        ..isVisible = _isScrollBarVisible;
    } finally {
      _isSyncingScrollBar = false;
    }
  }

  void _scrollBarChanged(PropertyChangedEvent event) {
    if (!identical(event.property, ScrollBar.valueProperty)) return;
    if (_isSyncingScrollBar) return;
    final value = event.newValue as double;
    if (value == _verticalOffset) return;
    // The thumb of the bar moved, so the text scrolls to the place that the
    // thumb stands at.
    scrollTo(value);
  }

  static bool _isHighSurrogate(int codeUnit) =>
      codeUnit >= 0xD800 && codeUnit <= 0xDBFF;

  static bool _isLowSurrogate(int codeUnit) =>
      codeUnit >= 0xDC00 && codeUnit <= 0xDFFF;
}
