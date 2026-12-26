import 'control_look.dart';
import 'cursor.dart';
import 'drawing.dart';
import 'document.dart';
import 'events.dart';
import 'focus_decoration.dart';
import 'geometry.dart';
import 'headless_text_layout.dart';
import 'observable.dart';
import 'properties.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'template_part.dart';
import 'templated_control.dart';
import 'text_buffer.dart';
import 'text_layout.dart';
import 'text_spans.dart';
import 'text_style.dart';
import 'text_style_range.dart';
import 'ui_element.dart';
import 'undo_stack.dart';

/// The editing core that the text controls share.
///
/// [TextBox] and [TextArea] edit the text the same way: the same buffer, the
/// same commands, the same composition and the same rules of the selection.
/// They differ in the axis of the text and in the way the content is scrolled,
/// and the subclasses answer that with the hooks of this class.
abstract class TextEditor extends TemplatedControl {
  TextEditor({
    required DuiProperty<dynamic, String> textProperty,
    required DuiProperty<dynamic, double> fontSizeProperty,
    required DuiProperty<dynamic, String?> fontFamilyProperty,
    required DuiProperty<dynamic, StateValue<Color>> colorProperty,
    required DuiProperty<dynamic, StateValue<Color>> backgroundProperty,
    required DuiProperty<dynamic, StateValue<Color>> selectionColorProperty,
    required DuiProperty<dynamic, StateValue<Color>> caretColorProperty,
    required DuiProperty<dynamic, StateValue<Color>> compositionColorProperty,
    required DuiProperty<dynamic, StateValue<Color>>
    compositionUnderlineColorProperty,
    required DuiProperty<dynamic, double> cornerRadiusProperty,
    required DuiProperty<dynamic, StateValue<Color>> borderColorProperty,
    required DuiProperty<dynamic, double> borderWidthProperty,
    required DuiProperty<dynamic, EdgeInsets> paddingProperty,
    required super.templateProperty,
    String text = '',
    double fontSize = 14,
    String? fontFamily,
    Color? color,
    Color? background,
    Color? selectionColor,
    Color? caretColor,
    Color? compositionColor,
    Color? compositionUnderlineColor,
    double? cornerRadius,
    Color? borderColor,
    double? borderWidth,
    EdgeInsets? padding,
  }) : _document = Document(buffer: TextBuffer(text: text)),
       _textProperty = textProperty,
       _fontSizeProperty = fontSizeProperty,
       _fontFamilyProperty = fontFamilyProperty,
       _colorProperty = colorProperty,
       _backgroundProperty = backgroundProperty,
       _selectionColorProperty = selectionColorProperty,
       _caretColorProperty = caretColorProperty,
       _compositionColorProperty = compositionColorProperty,
       _compositionUnderlineColorProperty = compositionUnderlineColorProperty,
       _cornerRadiusProperty = cornerRadiusProperty,
       _borderColorProperty = borderColorProperty,
       _borderWidthProperty = borderWidthProperty,
       _paddingProperty = paddingProperty {
    // The pointer stands over a field of text as the I-beam, so the shape
    // reaches the parts of the field too.
    cursor = Cursor.text;
    _textPart = TemplatePart('text', this);
    registerPart('text', _textPart);
    setValue(_textProperty, text);
    setValue(_fontSizeProperty, fontSize);
    setValue(_fontFamilyProperty, fontFamily);
    if (color != null) setValue(_colorProperty, StateValue.constant(color));
    if (background != null) {
      setValue(_backgroundProperty, StateValue.constant(background));
    }
    if (selectionColor != null) {
      setValue(_selectionColorProperty, StateValue.constant(selectionColor));
    }
    if (caretColor != null) {
      setValue(_caretColorProperty, StateValue.constant(caretColor));
    }
    if (compositionColor != null) {
      setValue(
        _compositionColorProperty,
        StateValue.constant(compositionColor),
      );
    }
    if (compositionUnderlineColor != null) {
      setValue(
        _compositionUnderlineColorProperty,
        StateValue.constant(compositionUnderlineColor),
      );
    }
    if (cornerRadius != null) {
      setValue(_cornerRadiusProperty, cornerRadius);
    }
    if (borderColor != null) {
      setValue(_borderColorProperty, StateValue.constant(borderColor));
    }
    if (borderWidth != null) {
      setValue(_borderWidthProperty, borderWidth);
    }
    if (padding != null) {
      setValue(_paddingProperty, padding);
    }
    buffer.addPropertyListener(_bufferChanged);
    _document.addPropertyListener(_documentChanged);
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.pointerMove, _pointerMove);
    addHandler(UIElement.pointerUp, _pointerUp);
    addHandler(UIElement.textInput, _textInput);
    addHandler(UIElement.textEditing, _textEditing);
    addHandler(UIElement.keyDown, _keyDown);
  }

  /// The name of the property that changes when the look of the pieces of
  /// the text changes.
  ///
  /// The property holds no value of its own: it tells the program that the
  /// look of the text changed, so a program that shows the state of the styles
  /// may show it again.
  static const stylesProperty = 'styles';

  /// The property that holds the text of the control.
  final DuiProperty<dynamic, String> _textProperty;

  /// The property that holds the size of the font of the control.
  final DuiProperty<dynamic, double> _fontSizeProperty;
  final DuiProperty<dynamic, String?> _fontFamilyProperty;

  /// The property that holds the color of the text of the control.
  final DuiProperty<dynamic, StateValue<Color>> _colorProperty;

  /// The property that holds the background of the control.
  final DuiProperty<dynamic, StateValue<Color>> _backgroundProperty;

  /// The property that holds the color of the selected text.
  final DuiProperty<dynamic, StateValue<Color>> _selectionColorProperty;

  /// The property that holds the color of the caret.
  final DuiProperty<dynamic, StateValue<Color>> _caretColorProperty;

  /// The property that holds the color of the composed text.
  final DuiProperty<dynamic, StateValue<Color>> _compositionColorProperty;

  /// The property that holds the color of the underline of the composed text.
  final DuiProperty<dynamic, StateValue<Color>>
  _compositionUnderlineColorProperty;

  /// The property that holds the radius of the corners of the control.
  final DuiProperty<dynamic, double> _cornerRadiusProperty;

  /// The property that holds the color of the outline of the control.
  final DuiProperty<dynamic, StateValue<Color>> _borderColorProperty;

  /// The property that holds the width of the outline of the control.
  final DuiProperty<dynamic, double> _borderWidthProperty;

  /// The property that holds the room around the text of the control.
  final DuiProperty<dynamic, EdgeInsets> _paddingProperty;

  /// The document of the text of the control.
  ///
  /// The document holds the text, the choice and the look of the pieces of the
  /// text, so a program may make a piece of the text bold, slanted, underlined
  /// or struck through.
  final Document _document;

  /// The text and the selection of the control.
  TextBuffer get buffer => _document.buffer;

  /// The document of the text of the control.
  ///
  /// The document holds the look of the pieces of the text, so a program may
  /// ask about it and change it: the tags of the toolkit stand for the bold,
  /// the slant, the underline and the line through the text.
  Document get document => _document;

  /// Makes the chosen text bold, or takes the bold away.
  ///
  /// The command works on the chosen text, and a caret takes the bold for the
  /// text that comes after it.
  void toggleBold() => _document.toggleTag(Document.strongTag);

  /// Makes the chosen text slanted, or takes the slant away.
  void toggleItalic() => _document.toggleTag(Document.emphasisTag);

  /// Draws a line under the chosen text, or takes the line away.
  void toggleUnderline() => _document.toggleTag(Document.underlineTag);

  /// Draws a line through the chosen text, or takes the line away.
  void toggleStrikethrough() => _document.toggleTag(Document.strikeTag);

  /// Whether the chosen text is bold.
  bool get isBoldActive => _document.isTagActive(Document.strongTag);

  /// Whether the chosen text is slanted.
  bool get isItalicActive => _document.isTagActive(Document.emphasisTag);

  /// Whether the chosen text is underlined.
  bool get isUnderlineActive => _document.isTagActive(Document.underlineTag);

  /// Whether the chosen text is struck through.
  bool get isStrikethroughActive => _document.isTagActive(Document.strikeTag);

  late final TemplatePart _textPart;
  WindowHost? _mountedHost;
  String _compositionText = '';
  TextSelection? _compositionSelection;
  final CachedTextLayout _measureLayout = CachedTextLayout();
  final CachedTextLayout _renderLayout = CachedTextLayout();
  bool _isSelecting = false;

  /// The color of the text of a field that rests.
  static const defaultColor = StateValue.constant(Color(0xFF000000));

  /// The background of a field that rests.
  static const defaultBackground = StateValue.constant(Color(0xFFFFFFFF));

  /// The color of the selected text.
  static const defaultSelectionColor = StateValue.constant(Color(0x5580CFFF));

  /// The color of the caret.
  static const defaultCaretColor = StateValue.constant(Color(0xFF202020));

  /// The color of the text that the input method composes.
  static const defaultCompositionColor = StateValue.constant(Color(0x5599CCFF));

  /// The color of the underline under the composed text.
  static const defaultCompositionUnderlineColor = StateValue.constant(
    Color(0xFF336699),
  );

  /// The radius of the corners of a field that rests.
  static const defaultCornerRadius = 0.0;

  /// The color of the outline of a field that rests.
  static const defaultBorderColor = StateValue.constant(Color.transparent);

  /// The width of the outline of a field that rests.
  static const defaultBorderWidth = 0.0;

  /// The room around the text of a field that rests.
  static const defaultPadding = EdgeInsets.symmetric(
    horizontal: 8,
    vertical: 4,
  );

  /// The text of the control.
  String get text => getValue(_textProperty);
  set text(String value) => setValue(_textProperty, value);

  /// The size of the font of the control.
  double get fontSize => getValue(_fontSizeProperty);
  set fontSize(double value) => setValue(_fontSizeProperty, value);

  /// The family of the font of the text.
  ///
  /// The family names the font of the text, and the system falls back to the
  /// font of its own when it has no font of that family. An empty family means
  /// that the font of the system is used.
  String? get fontFamily => getValue(_fontFamilyProperty);
  set fontFamily(String? value) => setValue(_fontFamilyProperty, value);

  /// The color of the text of the control.
  ///
  /// The value holds the color of the text in every state of the control.
  StateValue<Color> get color => getValue(_colorProperty);
  set color(StateValue<Color> value) => setValue(_colorProperty, value);

  /// The background of the control.
  ///
  /// The value holds the background in every state of the control.
  StateValue<Color> get background => getValue(_backgroundProperty);
  set background(StateValue<Color> value) =>
      setValue(_backgroundProperty, value);

  /// The color of the selected text.
  StateValue<Color> get selectionColor => getValue(_selectionColorProperty);
  set selectionColor(StateValue<Color> value) =>
      setValue(_selectionColorProperty, value);

  /// The color of the caret.
  StateValue<Color> get caretColor => getValue(_caretColorProperty);
  set caretColor(StateValue<Color> value) =>
      setValue(_caretColorProperty, value);

  /// The color of the text that the input method composes.
  StateValue<Color> get compositionColor => getValue(_compositionColorProperty);
  set compositionColor(StateValue<Color> value) =>
      setValue(_compositionColorProperty, value);

  /// The color of the underline under the composed text.
  StateValue<Color> get compositionUnderlineColor =>
      getValue(_compositionUnderlineColorProperty);
  set compositionUnderlineColor(StateValue<Color> value) =>
      setValue(_compositionUnderlineColorProperty, value);

  /// The color of the text that fits the state of the control right now.
  Color get resolvedColor =>
      color.resolve(state) ??
      defaultColor.resolve(state) ??
      const Color(0xFF000000);

  /// The background that fits the state of the control right now.
  Color get resolvedBackground =>
      background.resolve(state) ??
      defaultBackground.resolve(state) ??
      const Color(0xFFFFFFFF);

  /// The color of the selected text in the state of the control right now.
  Color get resolvedSelectionColor =>
      selectionColor.resolve(state) ??
      defaultSelectionColor.resolve(state) ??
      const Color(0x5580CFFF);

  /// The color of the caret in the state of the control right now.
  Color get resolvedCaretColor =>
      caretColor.resolve(state) ??
      defaultCaretColor.resolve(state) ??
      const Color(0xFF202020);

  /// The color of the composed text in the state of the control right now.
  Color get resolvedCompositionColor =>
      compositionColor.resolve(state) ??
      defaultCompositionColor.resolve(state) ??
      const Color(0x5599CCFF);

  /// The color of the underline under the composed text right now.
  Color get resolvedCompositionUnderlineColor =>
      compositionUnderlineColor.resolve(state) ??
      defaultCompositionUnderlineColor.resolve(state) ??
      const Color(0xFF336699);

  /// The radius of the corners of the control.
  double get cornerRadius => getValue(_cornerRadiusProperty);
  set cornerRadius(double value) => setValue(_cornerRadiusProperty, value);

  /// The radius of the corners of the control that is concentric with the
  /// surface the control stands in.
  double get resolvedCornerRadius => resolveCornerRadius(_cornerRadiusProperty);

  /// The ring of the focus follows the rounded corners of the field.
  @override
  FocusRingShape get defaultFocusRingShape => FocusRingShape.rounded;

  @override
  double get focusRingRadius => resolvedCornerRadius;

  /// The color of the outline of the control.
  StateValue<Color> get borderColor => getValue(_borderColorProperty);
  set borderColor(StateValue<Color> value) =>
      setValue(_borderColorProperty, value);

  /// The width of the outline of the control.
  double get borderWidth => getValue(_borderWidthProperty);
  set borderWidth(double value) => setValue(_borderWidthProperty, value);

  /// The room around the text of the control.
  EdgeInsets get padding => getValue(_paddingProperty);
  set padding(EdgeInsets value) => setValue(_paddingProperty, value);

  @override
  EdgeInsets get contentInsets => padding;

  /// The color of the outline that fits the state of the control right now.
  Color get resolvedBorderColor =>
      borderColor.resolve(state) ??
      defaultBorderColor.resolve(state) ??
      Color.transparent;

  /// The selected part of the text.
  TextSelection get selection => buffer.selection;
  set selection(TextSelection value) => buffer.selection = value;

  /// The offset of the caret in the text.
  int get caretOffset => buffer.caretOffset;

  /// The selected text.
  String get selectedText => buffer.selectedText;

  /// The text that the input method composes right now.
  String get compositionText => _compositionText;

  /// The range that the input method composes right now.
  TextSelection? get compositionSelection => _compositionSelection;

  /// Whether the input method composes a text right now.
  bool get hasComposition => _compositionText.isNotEmpty;

  /// The part of the control that holds the text.
  UIElement get textPart => _textPart;

  /// The distance between the top of the text area and the line of text.
  static const double _textTopOffset = 3;

  static const _headlessFactory = HeadlessTextLayoutFactory();

  /// The width the text is laid out in.
  ///
  /// A single line field lays the text out without a width limit and scrolls
  /// it horizontally, a multiline field wraps the text into the width of the
  /// area.
  double layoutWidthFor(Size availableSize);

  /// The horizontal offset of the text inside the area.
  double get horizontalScrollOffset => 0;

  /// The vertical offset of the text inside the area.
  double get verticalScrollOffset => 0;

  /// Whether the scroll of the content follows the caret.
  ///
  /// A single line field scrolls only to show the caret. A multiline field has
  /// a scroll of its own, and the user can scroll the text away from the
  /// caret.
  bool get scrollFollowsCaret => true;

  /// Keeps the caret inside the visible part of the text.
  void ensureCaretVisible([TextLayout? layout]);

  /// The height of the area that the input method shows its window near.
  double inputAreaHeight(Rect area, TextLayout layout) => area.height - 6;

  /// Moves the caret to the start of the line.
  void moveCaretToLineStart({bool extendSelection = false}) =>
      buffer.moveCaretToStart(extendSelection: extendSelection);

  /// Moves the caret to the end of the line.
  void moveCaretToLineEnd({bool extendSelection = false}) =>
      buffer.moveCaretToEnd(extendSelection: extendSelection);

  /// Handles the keys that the common editing keys do not cover.
  ///
  /// The control that returns true has handled the key.
  bool handleExtraKey(KeyEventArgs args) => false;

  /// The point of the screen where the text starts.
  ///
  /// The text starts at the start of the direction: the left edge of the area
  /// from left to right and its right edge from right to left. The offsets of
  /// the scroll move the text away from that start.
  Point contentOrigin(Rect area, double textWidth) {
    final left = isRightToLeft
        ? area.right - textWidth + horizontalScrollOffset
        : area.left - horizontalScrollOffset;
    return Point(left, area.top + _textTopOffset - verticalScrollOffset);
  }

  /// The layout of the text for the measure.
  TextLayout layoutForMeasure(Size availableSize) {
    final options = _optionsFor(layoutText(text), availableSize);
    // A field without a room for its text has no text.
    if (options.maxWidth.isNaN || options.maxWidth <= 0) {
      return const EmptyTextLayout();
    }
    final host = window;
    final factory = host?.textLayoutFactory ?? _headlessFactory;
    if (_renderLayout.matches(options, factory)) {
      _measureLayout.dispose();
      return _renderLayout.current!;
    }
    return _measureLayout.resolve(options, factory);
  }

  /// The layout of the text for the render.
  TextLayout layoutForRender(String displayText) {
    final options = _optionsFor(displayText, _textPart.bounds.size);
    // A field without a room for its text has no text.
    if (options.maxWidth.isNaN || options.maxWidth <= 0) {
      return const EmptyTextLayout();
    }
    final host = window;
    final factory = host?.textLayoutFactory ?? _headlessFactory;
    if (_measureLayout.matches(options, factory)) {
      _renderLayout.dispose();
      return _measureLayout.current!;
    }
    return _renderLayout.resolve(options, factory);
  }

  /// The character that hides the text of the field.
  ///
  /// A field without a character shows its text as it is. A field with a
  /// character shows that character instead of every character of the text,
  /// the way the field of a password hides its text.
  String? get maskCharacter => null;

  /// The text that the layout shows.
  ///
  /// The text of the field goes through the mask, so a field that hides its
  /// text lays out the mask instead of the text. The mask stands where the
  /// characters stand, so the caret and the choice keep their places.
  String layoutText(String value) {
    final mask = maskCharacter;
    if (mask == null || value.isEmpty) return value;
    return mask * value.length;
  }

  /// The text that the layout shows, with the composed text in it.
  String get displayText {
    final value = hasComposition
        ? text.replaceRange(selection.start, selection.end, compositionText)
        : text;
    return layoutText(value);
  }

  TextLayoutOptions _optionsFor(String value, Size availableSize) =>
      TextLayoutOptions(
        text: value,
        fontSize: fontSize,
        fontFamily: fontFamily,
        maxWidth: layoutWidthFor(availableSize),
        scale: window?.displayScale ?? 1,
        direction: flowDirection,
        spans: _spansFor(value),
      );

  /// The spans of the layout: the pieces of the text that have a look of
  /// their own.
  ///
  /// The spans come from the ranges of the document. The text that the input
  /// method composes is not a part of the document, so the ranges that stand
  /// behind it move with it.
  List<TextLayoutSpan> _spansFor(String value) {
    final ranges = _rangesForLayout();
    if (ranges.isEmpty) return const [];
    return layoutSpansOf(ranges, 0, value.length, styleOf: _styleOfRange);
  }

  /// The ranges of the document in the places of the text of the layout.
  List<TextStyleRange> _rangesForLayout() {
    final ranges = _document.ranges;
    if (ranges.isEmpty || !hasComposition) return ranges;
    final choice = selection;
    final shift = compositionText.length - (choice.end - choice.start);
    if (shift == 0) return ranges;
    return ranges
        .map(
          (range) => TextStyleRange(
            start: range.start > choice.end ? range.start + shift : range.start,
            end: range.end > choice.end ? range.end + shift : range.end,
            tag: range.tag,
            style: range.style,
          ),
        )
        .toList();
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

  void insertText(String value) {
    _clearComposition();
    buffer.insertText(value);
  }

  void deleteBackward() => buffer.deleteBackward();
  void deleteForward() => buffer.deleteForward();
  void moveCaret(int offset, {bool extendSelection = false}) =>
      buffer.moveCaret(offset, extendSelection: extendSelection);
  void selectAll() => buffer.selectAll();

  /// The stack of the changes of the text that can be taken back.
  UndoStack get undoStack => buffer.undoStack;

  /// Whether the last change of the text can be taken back.
  bool get canUndo => buffer.canUndo;

  /// Whether the last change that was taken back can be returned.
  bool get canRedo => buffer.canRedo;

  /// Takes the last change of the text back.
  ///
  /// The method returns whether a change was taken back: the control keeps
  /// quiet when there is nothing to take back.
  bool undo() => buffer.undo();

  /// Returns the last change of the text that was taken back.
  ///
  /// The method returns whether a change was returned: the control keeps
  /// quiet when there is nothing to return.
  bool redo() => buffer.redo();

  bool copySelection() {
    if (selection.isCollapsed) return false;
    return _mountedHost?.writeClipboardText(selectedText) ?? false;
  }

  bool cutSelection() {
    if (selection.isCollapsed || !copySelection()) return false;
    // The cut is a step of the undo of its own.
    buffer.replaceSelection('', mergeable: false);
    return true;
  }

  bool paste() {
    final value = _mountedHost?.readClipboardText();
    if (value == null || value.isEmpty) return false;
    // The paste is a step of the undo of its own.
    buffer.replaceSelection(value, mergeable: false);
    return true;
  }

  void _bufferChanged(PropertyChangedEvent event) {
    onBufferChanged();
    if (event.property == TextBuffer.textProperty && text != event.newValue) {
      text = event.newValue as String;
    }
    if (event.property == TextBuffer.selectionProperty) {
      invalidatePaint();
    }
    ensureCaretVisible();
    _syncTextInputArea();
  }

  /// Called when the text or the selection of the control changes.
  void onBufferChanged() {}

  /// The look of the pieces of the text changed, so the field draws the text
  /// again.
  void _documentChanged(PropertyChangedEvent event) {
    if (event.property != Document.rangesProperty &&
        event.property != Document.tagsProperty) {
      return;
    }
    invalidateMeasure();
    invalidatePaint();
    notifyPropertyChanged(stylesProperty, null, null);
  }

  /// Whether a press that comes from the given source belongs to the field.
  ///
  /// The field takes a press that comes from itself or from a part that only
  /// shows the text. A control that owns a part which takes the pointer
  /// itself — the scroll bar of a text area — answers with `false` for a
  /// press that comes from that part: the part keeps the press, and the field
  /// keeps its caret and its selection.
  bool takesPressFrom(Object? source) => true;

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled || args.button != PointerButton.primary) return;
    if (!takesPressFrom(args.originalSource)) return;
    _clearComposition();
    focus();
    buffer.moveCaret(_hitTestOffset(args.position));
    _isSelecting = true;
    capturePointer();
    args.handled = true;
  }

  void _pointerMove(Object sender, PointerEventArgs args) {
    if (!_isSelecting) return;
    buffer.moveCaret(_hitTestOffset(args.position), extendSelection: true);
    args.handled = true;
  }

  void _pointerUp(Object sender, PointerEventArgs args) {
    if (!_isSelecting || args.button != PointerButton.primary) return;
    buffer.moveCaret(_hitTestOffset(args.position), extendSelection: true);
    _cancelPointerSelection();
    args.handled = true;
  }

  int _hitTestOffset(Point position) {
    final area = _textPart.bounds;
    final layout = layoutForRender(text);
    final origin = contentOrigin(area, layout.width);
    final local = Point(position.x - origin.x, position.y - origin.y);
    final offset = layout.hitTest(local).offset.clamp(0, text.length);
    if (offset > 0 &&
        offset < text.length &&
        _isHighSurrogate(text.codeUnitAt(offset - 1)) &&
        _isLowSurrogate(text.codeUnitAt(offset))) {
      final before = offset - 1;
      final after = offset + 1;
      // The caret of the closer grapheme wins. The direction of the text
      // decides on which side of the pair the caret of a grapheme stands.
      final beforeX = layout.caretRect(before).left;
      final afterX = layout.caretRect(after).left;
      final midpoint = (beforeX + afterX) / 2;
      final isBefore = beforeX <= afterX
          ? local.x < midpoint
          : local.x > midpoint;
      return isBefore ? before : after;
    }
    return offset;
  }

  static bool _isHighSurrogate(int codeUnit) =>
      codeUnit >= 0xD800 && codeUnit <= 0xDBFF;

  static bool _isLowSurrogate(int codeUnit) =>
      codeUnit >= 0xDC00 && codeUnit <= 0xDFFF;

  void _cancelPointerSelection() {
    if (!_isSelecting) return;
    _isSelecting = false;
    _mountedHost?.releasePointer(this);
  }

  void _textInput(Object sender, TextInputEventArgs args) {
    insertText(args.text);
    args.handled = true;
  }

  void _textEditing(Object sender, TextEditingEventArgs args) {
    _compositionText = args.text;
    if (args.compositionStart >= 0 && args.compositionLength >= 0) {
      final start = args.compositionStart.clamp(0, args.text.length);
      final end = (args.compositionStart + args.compositionLength).clamp(
        start,
        args.text.length,
      );
      _compositionSelection = TextSelection(
        baseOffset: start,
        extentOffset: end,
      );
    } else {
      _compositionSelection = null;
    }
    invalidatePaint();
    args.handled = true;
  }

  void _clearComposition() {
    if (_compositionText.isEmpty && _compositionSelection == null) return;
    _compositionText = '';
    _compositionSelection = null;
    invalidatePaint();
  }

  void _keyDown(Object sender, KeyEventArgs args) {
    if (handleExtraKey(args)) {
      _clearComposition();
      args.handled = true;
      return;
    }
    final shortcut = args.primaryShortcutPressed;
    switch (args.key) {
      case 'left':
        buffer.moveCaretLeft(
          byWord: shortcut,
          extendSelection: args.shiftPressed,
        );
      case 'right':
        buffer.moveCaretRight(
          byWord: shortcut,
          extendSelection: args.shiftPressed,
        );
      case 'home':
        moveCaretToLineStart(extendSelection: args.shiftPressed);
      case 'end':
        moveCaretToLineEnd(extendSelection: args.shiftPressed);
      case 'backspace':
        buffer.deleteBackward();
      case 'delete':
        buffer.deleteForward();
      case 'a' when shortcut:
        selectAll();
      case 'b' when shortcut:
        toggleBold();
      case 'i' when shortcut:
        toggleItalic();
      case 'u' when shortcut:
        toggleUnderline();
      case 'x' when shortcut && args.shiftPressed:
        toggleStrikethrough();
      case 'c' when shortcut:
        copySelection();
      case 'x' when shortcut:
        cutSelection();
      case 'v' when shortcut:
        paste();
      case 'z' when shortcut && !args.shiftPressed:
        buffer.undo();
      case 'z' when shortcut && args.shiftPressed:
        buffer.redo();
      default:
        return;
    }
    _clearComposition();
    args.handled = true;
  }

  @override
  void onMounted() {
    _mountedHost = window;
    invalidateMeasure();
    if (isFocused) window?.startTextInput(this);
  }

  @override
  void onUnmounted() {
    _cancelPointerSelection();
    _clearComposition();
    _measureLayout.dispose();
    _renderLayout.dispose();
    invalidateMeasure();
    if (isFocused) _mountedHost?.stopTextInput(this);
    _mountedHost = null;
  }

  @override
  SemanticsRole get semanticsRole => SemanticsRole.textBox;

  /// The field answers the press itself: the caret goes to the place of the
  /// press, so the press belongs to the field and not to the container of it.
  @override
  bool get handlesPointerPress => true;

  @override
  String get semanticsValue => text;

  @override
  SemanticsState get semanticsState => SemanticsState(
    focused: isFocused,
    disabled: !isEnabled,
    editable: isEnabled,
  );

  @override
  (int, int)? get semanticsSelection =>
      (buffer.selection.start, buffer.selection.end);

  @override
  void onDisposed() {
    _measureLayout.dispose();
    _renderLayout.dispose();
  }

  @override
  void onFocusChanged(bool value) {
    if (value) {
      window?.startTextInput(this);
      _syncTextInputArea();
    } else {
      _cancelPointerSelection();
      _clearComposition();
      _mountedHost?.stopTextInput(this);
    }
  }

  @override
  void onTextInputActivated() => _syncTextInputArea();

  @override
  void arrangeCore(Rect finalRect) {
    super.arrangeCore(finalRect);
    if (scrollFollowsCaret) ensureCaretVisible();
    _syncTextInputArea();
  }

  void _syncTextInputArea() {
    if (scrollFollowsCaret) ensureCaretVisible();
    final host = _mountedHost;
    if (host == null || !isFocused) return;
    final area = _textPart.bounds;
    final width = area.width.clamp(1.0, double.infinity);
    final layout = layoutForRender(text);
    final origin = contentOrigin(area, layout.width);
    final cursorX = origin.x - area.left + layout.caretRect(caretOffset).left;
    host.updateTextInputArea(
      this,
      Rect.fromLTWH(
        area.left,
        area.top + _textTopOffset,
        width,
        inputAreaHeight(area, layout).clamp(1.0, double.infinity),
      ),
      cursorX,
    );
  }

  @override
  void onDuiPropertyChanged<T>(
    DuiProperty<dynamic, T> property,
    T oldValue,
    T newValue,
  ) {
    if (identical(property, _textProperty) && buffer.text != newValue) {
      _clearComposition();
      buffer.text = newValue as String;
    }
    super.onDuiPropertyChanged(property, oldValue, newValue);
  }

  @override
  Size measureContentCore(Size availableSize) {
    final size = _textPart.measure(availableSize);
    final room = padding;
    return Size(size.width + room.horizontal, size.height + room.vertical);
  }

  @override
  Size measurePart(UIElement part, Size availableSize) {
    if (!identical(part, _textPart)) {
      return super.measurePart(part, availableSize);
    }
    final layout = layoutForMeasure(availableSize);
    return Size(layout.width, layout.height);
  }

  @override
  Rect partRect(UIElement part, Rect contentRect) {
    if (!identical(part, _textPart)) {
      return super.partRect(part, contentRect);
    }
    return contentRect.deflate(padding);
  }

  @override
  void renderContentCore(DrawingContext context) {
    final radius = resolvedCornerRadius;
    paintControlFrame(
      context,
      bounds,
      resolvedLook,
      resolvedBackground,
      borderColor: resolvedBorderColor,
      borderWidth: borderWidth,
      radiusX: radius,
      radiusY: radius,
    );
  }

  @override
  void renderPart(UIElement part, DrawingContext context) {
    if (!identical(part, _textPart)) return;
    final area = _textPart.bounds;
    final compositionBase = selection.start;
    final displayText = this.displayText;
    final layout = layoutForRender(displayText);
    ensureCaretVisible(layout);
    final origin = contentOrigin(area, layout.width);

    context.pushClipRect(area);
    try {
      if (!hasComposition && !selection.isCollapsed) {
        for (final rect in layout.selectionRects(
          selection.start,
          selection.end,
        )) {
          context.drawRect(
            Rect.fromLTWH(
              origin.x + rect.left,
              origin.y + rect.top,
              rect.width,
              rect.height,
            ),
            Paint(resolvedSelectionColor),
          );
        }
      }

      if (hasComposition) {
        final active =
            compositionSelection ??
            TextSelection(baseOffset: 0, extentOffset: compositionText.length);
        for (final rect in layout.selectionRects(
          compositionBase + active.start,
          compositionBase + active.end,
        )) {
          context.drawRect(
            Rect.fromLTWH(
              origin.x + rect.left,
              origin.y + rect.top,
              rect.width,
              rect.height,
            ),
            Paint(resolvedCompositionColor),
          );
        }
        for (final rect in layout.selectionRects(
          compositionBase,
          compositionBase + compositionText.length,
        )) {
          context.drawRect(
            Rect.fromLTWH(
              origin.x + rect.left,
              origin.y + rect.bottom - 1,
              rect.width,
              2,
            ),
            Paint(resolvedCompositionUnderlineColor),
          );
        }
      }
      layout.draw(context, origin, paint: Paint(resolvedColor));

      if (isFocused && !hasComposition && selection.isCollapsed) {
        final caret = layout.caretRect(caretOffset);
        context.drawRect(
          Rect.fromLTWH(
            origin.x + caret.left,
            origin.y + caret.top,
            1,
            caret.height > 0 ? caret.height : layout.height,
          ),
          Paint(resolvedCaretColor),
        );
      }
    } finally {
      context.popClip();
    }
  }
}
