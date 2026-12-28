import 'colors.dart';
import 'control_template.dart';
import 'cursor.dart';
import 'drawing.dart';
import 'ellipsize.dart';
import 'events.dart';
import 'geometry.dart';
import 'observable.dart';
import 'properties.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'templated_control.dart';
import 'text_buffer.dart';
import 'text_rendering.dart';
import 'ui_element.dart';

/// A label whose text can be chosen and copied.
///
/// The control follows the label of GTK that can be selected: the pointer
/// chooses a part of the text, the choice stands under the text, and `Ctrl+C`
/// puts the chosen text into the clipboard. A click that does not drag clears
/// the choice, and `Ctrl+A` chooses the whole text.
///
/// The control takes the focus when the pointer chooses a part of the text, so
/// the keyboard reaches it. The choice is a range of the text in the offsets of
/// the code units of UTF-16, the same way the choice of a field of text is.
final class SelectableLabel extends TemplatedControl with TextRendering {
  SelectableLabel({
    String text = '',
    double fontSize = 14,
    Color color = Colors.black,
    Color selectionColor = defaultSelectionColor,
    Color caretColor = defaultCaretColor,
    TextAlignment alignment = TextAlignment.start,
    Ellipsize ellipsize = Ellipsize.none,
    this.onSelectionChanged,
  }) : _alignment = alignment,
       super(templateProperty: templateProperty) {
    setValue(textProperty, text);
    setValue(fontSizeProperty, fontSize);
    setValue(colorProperty, StateValue.constant(color));
    setValue(selectionColorProperty, StateValue.constant(selectionColor));
    setValue(caretColorProperty, StateValue.constant(caretColor));
    setValue(UIElement.ellipsizeProperty, ellipsize);
    // The pointer stands over a text that can be chosen as the I-beam, the
    // way it stands over a field of text.
    cursor = Cursor.text;
    addPropertyListener(_propertyChanged);
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.pointerMove, _pointerMove);
    addHandler(UIElement.pointerUp, _pointerUp);
    addHandler(UIElement.keyDown, _keyDown);
  }

  /// The color of the chosen text.
  static const Color defaultSelectionColor = Color(0x333584E4);

  /// The color of the caret of the text.
  static const Color defaultCaretColor = Color(0xFF3584E4);

  /// The color of the chosen text.
  static const defaultSelectionColorProperty = StateValue.constant(
    defaultSelectionColor,
  );

  /// The default color of the caret.
  static const defaultCaretColorProperty = StateValue.constant(
    defaultCaretColor,
  );

  static const templateProperty =
      DuiProperty<SelectableLabel, ControlTemplate<SelectableLabel>?>(
        name: 'template',
        defaultValue: null,
        affectsMeasure: true,
        affectsPaint: true,
      );

  static const textProperty = DuiProperty<SelectableLabel, String>(
    name: 'text',
    defaultValue: '',
    affectsMeasure: true,
    affectsPaint: true,
  );

  static const fontSizeProperty = DuiProperty<SelectableLabel, double>(
    name: 'fontSize',
    defaultValue: 14,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the text of a label that rests.
  static const defaultColor = StateValue.constant(Colors.black);

  /// The color of the text of the label.
  static const colorProperty = DuiProperty<SelectableLabel, StateValue<Color>>(
    name: 'color',
    defaultValue: defaultColor,
    affectsPaint: true,
  );

  /// The color of the chosen text.
  static const selectionColorProperty =
      DuiProperty<SelectableLabel, StateValue<Color>>(
        name: 'selectionColor',
        defaultValue: StateValue.constant(defaultSelectionColor),
        affectsPaint: true,
      );

  /// The color of the caret of the text.
  static const caretColorProperty =
      DuiProperty<SelectableLabel, StateValue<Color>>(
        name: 'caretColor',
        defaultValue: StateValue.constant(defaultCaretColor),
        affectsPaint: true,
      );

  TextAlignment _alignment;
  TextSelection _selection = const TextSelection.collapsed(0);
  bool _isSelecting = false;
  WindowHost? _mountedHost;

  String get text => getValue(textProperty);
  set text(String value) => setValue(textProperty, value);

  double get fontSize => getValue(fontSizeProperty);
  set fontSize(double value) => setValue(fontSizeProperty, value);

  /// The color of the text of the label.
  StateValue<Color> get color => getValue(colorProperty);
  set color(StateValue<Color> value) => setValue(colorProperty, value);

  /// The color of the chosen text.
  StateValue<Color> get selectionColor => getValue(selectionColorProperty);
  set selectionColor(StateValue<Color> value) =>
      setValue(selectionColorProperty, value);

  /// The color of the caret of the text.
  StateValue<Color> get caretColor => getValue(caretColorProperty);
  set caretColor(StateValue<Color> value) =>
      setValue(caretColorProperty, value);

  /// The color of the text that fits the state of the label right now.
  Color get resolvedColor =>
      color.resolve(state) ?? defaultColor.resolve(state) ?? Colors.black;

  /// The color of the chosen text that fits the state of the label right now.
  Color get resolvedSelectionColor =>
      selectionColor.resolve(state) ??
      defaultSelectionColorProperty.resolve(state) ??
      defaultSelectionColor;

  /// The color of the caret that fits the state of the label right now.
  Color get resolvedCaretColor =>
      caretColor.resolve(state) ??
      defaultCaretColorProperty.resolve(state) ??
      defaultCaretColor;

  TextAlignment get alignment => _alignment;
  set alignment(TextAlignment value) {
    if (_alignment == value) return;
    _alignment = value;
    invalidateMeasure();
  }

  /// The chosen part of the text.
  TextSelection get selection => _selection;
  set selection(TextSelection value) {
    if (_selection == value) return;
    _selection = value;
    invalidatePaint();
    onSelectionChanged?.call();
  }

  /// The chosen text.
  String get selectedText {
    final start = _selection.start;
    final end = _selection.end;
    if (start >= end) return '';
    return text.substring(start, end);
  }

  /// The listener that hears about the change of the choice.
  VoidListener? onSelectionChanged;

  /// Chooses the whole text.
  void selectAll() {
    selection = TextSelection(baseOffset: 0, extentOffset: text.length);
  }

  /// Takes the choice away.
  void clearSelection() {
    selection = TextSelection.collapsed(_selection.baseOffset);
  }

  /// Puts the chosen text into the clipboard.
  ///
  /// The method returns whether the text went into the clipboard: there is
  /// nothing to copy when no text is chosen.
  bool copySelection() {
    final value = selectedText;
    if (value.isEmpty) return false;
    return _mountedHost?.writeClipboardText(value) ?? false;
  }

  @override
  ControlTemplate<SelectableLabel>? get template =>
      super.template as ControlTemplate<SelectableLabel>?;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.label;

  @override
  String get semanticsName => text;

  @override
  Size measureContentCore(Size availableSize) {
    final layout = textLayout(
      text: text,
      fontSize: fontSize,
      maxWidth: availableSize.width,
      alignment: alignment,
    );
    return Size(layout.width, layout.height);
  }

  @override
  void renderContentCore(DrawingContext context) {
    final layout = textLayout(
      text: text,
      fontSize: fontSize,
      maxWidth: bounds.width,
      alignment: alignment,
    );
    final origin = Point(bounds.left, bounds.top);

    // The chosen text stands under the text, and the caret stands in the
    // place of the text when the label holds the focus.
    if (!_selection.isCollapsed) {
      for (final rect in layout.selectionRects(
        _selection.start,
        _selection.end,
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
    } else if (isFocused) {
      final rect = layout.caretRect(_selection.baseOffset);
      if (rect.height > 0) {
        context.drawRect(
          Rect.fromLTWH(
            origin.x + rect.left,
            origin.y + rect.top,
            rect.width > 0 ? rect.width : 1,
            rect.height,
          ),
          Paint(resolvedCaretColor),
        );
      }
    }

    drawTextInside(
      context,
      layout,
      position: origin,
      paint: Paint(resolvedColor),
    );
  }

  @override
  void onMounted() {
    _mountedHost = window;
    invalidateMeasure();
  }

  @override
  void onUnmounted() {
    _cancelPointerSelection();
    _mountedHost = null;
    releaseTextLayout();
    invalidateMeasure();
  }

  @override
  void onDisposed() => releaseTextLayout();

  /// The text of the label changed.
  void _propertyChanged(PropertyChangedEvent event) {
    if (!identical(event.property, textProperty)) return;
    // The choice cannot stand outside of the text.
    final length = text.length;
    final base = _selection.baseOffset.clamp(0, length);
    final extent = _selection.extentOffset.clamp(0, length);
    if (base == _selection.baseOffset && extent == _selection.extentOffset) {
      return;
    }
    selection = TextSelection(baseOffset: base, extentOffset: extent);
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled || args.button != PointerButton.primary) return;
    focus();
    selection = TextSelection.collapsed(_offsetAt(args.position));
    _isSelecting = true;
    capturePointer();
    args.handled = true;
  }

  void _pointerMove(Object sender, PointerEventArgs args) {
    if (!_isSelecting) return;
    selection = TextSelection(
      baseOffset: _selection.baseOffset,
      extentOffset: _offsetAt(args.position),
    );
    args.handled = true;
  }

  void _pointerUp(Object sender, PointerEventArgs args) {
    if (!_isSelecting || args.button != PointerButton.primary) return;
    selection = TextSelection(
      baseOffset: _selection.baseOffset,
      extentOffset: _offsetAt(args.position),
    );
    _cancelPointerSelection();
    args.handled = true;
  }

  void _keyDown(Object sender, KeyEventArgs args) {
    final shortcut = args.primaryShortcutPressed;
    switch (args.key) {
      case 'a' when shortcut:
        selectAll();
        args.handled = true;
      case 'c' when shortcut:
        copySelection();
        args.handled = true;
      case 'insert' when shortcut:
        // The keyboard of Windows copies the chosen text with Ctrl+Insert.
        copySelection();
        args.handled = true;
    }
  }

  /// The offset of the text under the point.
  int _offsetAt(Point position) {
    final layout = textLayout(
      text: text,
      fontSize: fontSize,
      maxWidth: bounds.width,
      alignment: alignment,
    );
    final local = Point(position.x - bounds.left, position.y - bounds.top);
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

  void _cancelPointerSelection() {
    if (!_isSelecting) return;
    _isSelecting = false;
    _mountedHost?.releasePointer(this);
  }

  static bool _isHighSurrogate(int codeUnit) =>
      codeUnit >= 0xD800 && codeUnit <= 0xDBFF;

  static bool _isLowSurrogate(int codeUnit) =>
      codeUnit >= 0xDC00 && codeUnit <= 0xDFFF;
}
