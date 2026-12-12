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
import 'state_value.dart';
import 'syntax_registry.dart';
import 'template_part.dart';
import 'templated_control.dart';
import 'text_buffer.dart';
import 'text_embed.dart';
import 'text_layout.dart';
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
    Color? color,
    Color? background,
    Color? selectionColor,
    Color? caretColor,
    bool readOnly = false,
  }) : _document = document ?? Document(),
       _readOnly = readOnly {
    _contentPart = TemplatePart('content', this);
    registerPart('content', _contentPart);
    _scrollBar = ScrollBar(orientation: Orientation.vertical);
    registerPart('verticalScrollBar', _scrollBar);
    _scrollBar.addPropertyListener(_scrollBarChanged);
    setValue(fontSizeProperty, fontSize);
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
    _document.addPropertyListener(_documentChanged);
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.pointerMove, _pointerMove);
    addHandler(UIElement.pointerUp, _pointerUp);
    addHandler(UIElement.textInput, _textInput);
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

  static const _headlessFactory = HeadlessTextLayoutFactory();

  late final TemplatePart _contentPart;
  late final ScrollBar _scrollBar;
  final List<_BlockLayout> _blocks = <_BlockLayout>[];
  final Map<String, UIElement> _embedWidgets = <String, UIElement>{};
  Document _document;
  bool _readOnly;
  TextEmbedBuilder? _embedBuilder;
  TextEmbedPainter? _embedPainter;
  SyntaxRegistry _syntaxRegistry = SyntaxRegistry();
  double _contentHeight = 0;
  double _verticalOffset = 0;
  bool _isScrollBarVisible = false;
  bool _isSyncingScrollBar = false;
  bool _isSelecting = false;

  /// The document that the control shows.
  Document get document => _document;

  set document(Document value) {
    if (identical(_document, value)) return;
    _document.removePropertyListener(_documentChanged);
    _document = value;
    _document.addPropertyListener(_documentChanged);
    invalidateMeasure();
    invalidatePaint();
  }

  /// The size of the font of the text.
  double get fontSize => getValue(fontSizeProperty);
  set fontSize(double value) => setValue(fontSizeProperty, value);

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
  UIElement? hitTestContentCore(Point position) => _embedWidgetAt(position);

  @override
  UIElement? hitTestPart(UIElement part, Point position) {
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
  List<(TextEmbed, Rect)> _embedBoxes() {
    final result = <(TextEmbed, Rect)>[];
    final area = _contentPart.bounds;
    for (final entry in _blocks) {
      final layout = entry.layout;
      if (layout == null) continue;
      final boxes = layout.placeholderRects();
      final embeds = entry.embeds;
      for (
        var index = 0;
        index < embeds.length && index < boxes.length;
        index++
      ) {
        final box = boxes[index];
        result.add((
          embeds[index],
          Rect.fromLTWH(
            area.left + entry.indent + box.left,
            area.top + entry.top - _verticalOffset + box.top,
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
    invalidateArrange();
    invalidatePaint();
    _syncScrollBar();
    return true;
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
    if (isFocused) window?.stopTextInput(this);
    _releaseLayouts();
  }

  @override
  void onFocusChanged(bool value) {
    if (value) {
      window?.startTextInput(this);
    } else {
      _cancelPointerSelection();
      window?.stopTextInput(this);
    }
    invalidatePaint();
  }

  @override
  void onDisposed() {
    _document.removePropertyListener(_documentChanged);
    _releaseEmbedWidgets();
    _releaseLayouts();
  }

  void _releaseLayouts() {
    for (final entry in _blocks) {
      entry.layout?.dispose();
    }
    _blocks.clear();
  }

  void _documentChanged(PropertyChangedEvent event) {
    _syncEmbedWidgets();
    invalidateMeasure();
    invalidatePaint();
  }

  @override
  Size measurePart(UIElement part, Size availableSize) {
    if (!identical(part, _contentPart)) {
      return super.measurePart(part, availableSize);
    }
    var size = Size.zero;
    for (var pass = 0; pass < 4; pass++) {
      final width = math
          .max(
            0.0,
            availableSize.width -
                (_isScrollBarVisible ? scrollBarThickness : 0),
          )
          .toDouble();
      _updateLayouts(width);
      size = Size(width, _contentHeight);
      final visible =
          availableSize.height.isFinite &&
          _contentHeight > availableSize.height;
      if (visible == _isScrollBarVisible) break;
      _isScrollBarVisible = visible;
    }
    return size;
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
    if (!identical(part, _contentPart) || !_isScrollBarVisible) return rect;
    final width = math.max(0.0, rect.width - scrollBarThickness).toDouble();
    return Rect.fromLTWH(
      isRightToLeft ? rect.left + scrollBarThickness : rect.left,
      rect.top,
      width,
      rect.height,
    );
  }

  @override
  void arrangeCore(Rect finalRect) {
    _verticalOffset = _verticalOffset.clamp(0.0, _maximumOffset);
    super.arrangeCore(finalRect);
    _syncScrollBar();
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
      final text = _document.text;
      for (final entry in _blocks) {
        final origin = Point(
          area.left + entry.indent,
          area.top + entry.top - _verticalOffset,
        );
        final layout = entry.layout;
        if (layout == null) continue;
        final blockStart = entry.block.start;
        final blockEnd = entry.block.end;
        if (!selection.isCollapsed) {
          final from = math.max(selection.start, blockStart) - blockStart;
          final to = math.min(selection.end, blockEnd) - blockStart;
          if (to > from) {
            for (final rect in layout.selectionRects(from, to)) {
              context.drawRect(
                Rect.fromLTWH(
                  origin.x + rect.left,
                  origin.y + rect.top,
                  rect.width,
                  rect.height,
                ),
                Paint(selectionColor.resolve(state) ?? const Color(0x5580CFFF)),
              );
            }
          }
        }
        layout.draw(
          context,
          origin,
          paint: Paint(color.resolve(state) ?? const Color(0xFF000000)),
        );
        _renderEmbeds(context, entry, origin);
      }

      if (isFocused && selection.isCollapsed) {
        final entry = _entryAt(caretOffset);
        final layout = entry?.layout;
        if (layout != null) {
          final caret = layout.caretRect(caretOffset - entry!.block.start);
          context.drawRect(
            Rect.fromLTWH(
              area.left + entry.indent + caret.left,
              area.top + entry.top - _verticalOffset + caret.top,
              1,
              caret.height > 0 ? caret.height : layout.height,
            ),
            Paint(caretColor.resolve(state) ?? const Color(0xFF202020)),
          );
        }
      }
      if (text.isEmpty) return;
    } finally {
      context.popClip();
    }
  }

  /// Draws the objects of the block.
  ///
  /// Every object takes a box in the line of the text, and the box is the
  /// place of the object on the screen. The painter of the program draws the
  /// object in the box, and the widget of the program stands on top of the
  /// drawing.
  void _renderEmbeds(DrawingContext context, _BlockLayout entry, Point origin) {
    final embeds = entry.embeds;
    if (embeds.isEmpty) return;
    final layout = entry.layout;
    if (layout == null) return;
    final boxes = layout.placeholderRects();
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
  void _ensureEmbedWidgets(List<TextEmbed> embeds) {
    if (_embedBuilder == null) return;
    for (final embed in embeds) {
      if (_embedWidgets.containsKey(embed.id)) continue;
      _widgetFor(embed);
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

  /// The layout of the blocks of the document.
  void _updateLayouts(double width) {
    final text = _document.text;
    final factory = window?.textLayoutFactory ?? _headlessFactory;
    final previous = <DocumentBlock, _BlockLayout>{};
    for (final entry in _blocks) {
      previous[entry.block] = entry;
    }
    final result = <_BlockLayout>[];
    var top = 0.0;
    for (final block in _document.blocks) {
      final entry = previous.remove(block) ?? _BlockLayout(block);
      entry.block = block;
      entry.embeds = _embedsFor(block);
      _ensureEmbedWidgets(entry.embeds);
      final options = _optionsFor(block, text, width);
      if (entry.options != options || entry.layout == null) {
        entry.layout?.dispose();
        entry.layout = factory.create(options);
        entry.options = options;
      }
      entry.top = top;
      entry.height = entry.layout?.height ?? 0;
      entry.indent = _indentFor(block);
      top += entry.height + _spacingAfter(block);
      result.add(entry);
    }
    for (final entry in previous.values) {
      entry.layout?.dispose();
    }
    _blocks
      ..clear()
      ..addAll(result);
    _contentHeight = top;
  }

  /// The options of the layout of the block.
  TextLayoutOptions _optionsFor(
    DocumentBlock block,
    String text,
    double width,
  ) {
    final start = block.start.clamp(0, text.length);
    final end = block.end.clamp(start, text.length);
    return TextLayoutOptions(
      text: text.substring(start, end),
      fontSize: _fontSizeFor(block),
      fontFamily: _fontFamilyFor(block),
      maxWidth: width,
      scale: window?.displayScale ?? 1,
      direction: flowDirection,
      spans: _spansFor(block, start, end),
      placeholders: _placeholdersFor(block, start, end),
    );
  }

  /// The objects that stand inside the block.
  List<TextEmbed> _embedsFor(DocumentBlock block) {
    final embeds = <TextEmbed>[];
    for (final embed in _document.embeds) {
      if (embed.end <= block.start || embed.start >= block.end) continue;
      embeds.add(embed);
    }
    return embeds;
  }

  /// The places of the block that hold an object.
  ///
  /// Every object of the block takes a box of its own size, and the letters
  /// that stand for the object are not drawn.
  List<TextLayoutPlaceholder> _placeholdersFor(
    DocumentBlock block,
    int start,
    int end,
  ) {
    final placeholders = <TextLayoutPlaceholder>[];
    for (final embed in _embedsFor(block)) {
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
    final ranges = _rangesFor(block);
    final syntax = _syntaxFor(block, start, end);
    if (ranges.isEmpty && syntax.isEmpty) return const [];
    final borders = <int>{start, end};
    for (final range in ranges) {
      borders
        ..add(range.start.clamp(start, end))
        ..add(range.end.clamp(start, end));
    }
    for (final range in syntax) {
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
      final style = _styleAt(ranges, syntax, from);
      if (style.isEmpty) continue;
      spans.add(
        TextLayoutSpan(
          start: from - start,
          end: to - start,
          bold: style.bold == true,
          italic: style.italic == true,
          underline: style.underline == true,
          color: style.color,
        ),
      );
    }
    return spans;
  }

  /// The ranges of the document that fall inside the block.
  List<TextStyleRange> _rangesFor(DocumentBlock block) {
    final ranges = <TextStyleRange>[];
    for (final range in _document.ranges) {
      if (range.end <= block.start || range.start >= block.end) continue;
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
    final text = _document.text.substring(start, end);
    final ranges = <TextStyleRange>[];
    for (final range in highlighter.highlight(text)) {
      final from = start + range.start;
      final to = start + range.end;
      if (to <= from) continue;
      ranges.add(TextStyleRange(start: from, end: to, style: range.style));
    }
    return ranges;
  }

  /// The look of the text at the place of the document.
  ///
  /// The highlight of the syntax is the base, the look of the tags comes on
  /// top of it, and the look that the ranges carry by themselves comes on top
  /// of that, so the look of a piece of text does not depend on the order in
  /// which the ranges were made.
  TextStyle _styleAt(
    List<TextStyleRange> ranges,
    List<TextStyleRange> syntax,
    int offset,
  ) {
    var style = TextStyle();
    for (final range in syntax) {
      if (!range.covers(offset)) continue;
      style = style.merge(range.style);
    }
    for (final range in ranges) {
      final name = range.tag;
      if (name == null || !range.covers(offset)) continue;
      final tag = _document.tagTable.lookup(name);
      if (tag != null) style = style.merge(tag.style);
    }
    for (final range in ranges) {
      if (range.tag != null || !range.covers(offset)) continue;
      style = style.merge(range.style);
    }
    return style;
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
    return null;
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

  /// The block that holds the place.
  _BlockLayout? _entryAt(int offset) {
    for (final entry in _blocks) {
      if (offset < entry.block.start || offset > entry.block.end) continue;
      return entry;
    }
    if (_blocks.isEmpty) return null;
    return offset < _blocks.first.block.start ? _blocks.first : _blocks.last;
  }

  /// The place of the text under the point.
  int _offsetAt(Point position) {
    final area = _contentPart.bounds;
    final y = position.y - area.top + _verticalOffset;
    _BlockLayout? entry;
    for (final candidate in _blocks) {
      if (y < candidate.top || y > candidate.top + candidate.height) continue;
      entry = candidate;
      break;
    }
    entry ??= _blocks.isEmpty
        ? null
        : (y < _blocks.first.top ? _blocks.first : _blocks.last);
    final layout = entry?.layout;
    if (entry == null || layout == null) return 0;
    final local = Point(
      position.x - area.left - entry.indent,
      position.y - area.top + _verticalOffset - entry.top,
    );
    final hit = layout.hitTest(local);
    return (entry.block.start + hit.offset).clamp(0, _document.text.length);
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled || args.button != PointerButton.primary) return;
    focus();
    _document.buffer.moveCaret(_offsetAt(args.position));
    _isSelecting = true;
    capturePointer();
    args.handled = true;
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
    _document.buffer.insertText(args.text);
    args.handled = true;
  }

  void _mouseWheel(Object sender, MouseWheelEventArgs args) {
    if (!isEnabled) return;
    // The wheel is a physical device: a positive delta means that the wheel
    // goes away from the user, so the text goes down.
    args.handled = scrollBy(-args.deltaY * wheelScrollDistance);
  }

  void _keyDown(Object sender, KeyEventArgs args) {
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
    final entry = _entryAt(_document.caretOffset);
    final layout = entry?.layout;
    if (entry == null || layout == null) return;
    final caret = layout.caretRect(_document.caretOffset - entry.block.start);
    final lineHeight = caret.height > 0 ? caret.height : layout.height;
    final hit = layout.hitTest(
      Point(caret.left, caret.top + direction * lineHeight),
    );
    _document.buffer.moveCaret(
      (entry.block.start + hit.offset).clamp(0, _document.text.length),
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
    _verticalOffset = value;
    invalidateArrange();
    invalidatePaint();
  }

  static bool _isHighSurrogate(int codeUnit) =>
      codeUnit >= 0xD800 && codeUnit <= 0xDBFF;

  static bool _isLowSurrogate(int codeUnit) =>
      codeUnit >= 0xDC00 && codeUnit <= 0xDFFF;
}

/// The layout of one block of the document.
final class _BlockLayout {
  _BlockLayout(this.block);

  DocumentBlock block;

  /// The objects that stand inside the block.
  List<TextEmbed> embeds = const [];

  TextLayout? layout;
  TextLayoutOptions? options;
  double top = 0;
  double height = 0;
  double indent = 0;
}
