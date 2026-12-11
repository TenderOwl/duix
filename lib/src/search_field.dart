import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'properties.dart';
import 'state_value.dart';
import 'text_box.dart';
import 'text_rendering.dart';
import 'ui_element.dart';

/// A field of a search with a sign that takes the text away.
///
/// The control follows the field of a search of GTK: the field holds the text
/// of the search, the sign at the end of it takes the text away, and the
/// Escape key takes the text away too. The program hears about every change
/// of the text, so it searches without waiting for the Enter key.
class SearchField extends TextBox with TextRendering {
  SearchField({
    super.text,
    super.fontSize,
    super.color,
    super.background,
    super.selectionColor,
    super.caretColor,
    super.compositionColor,
    super.compositionUnderlineColor,
    super.cornerRadius,
    super.borderColor,
    super.borderWidth,
  }) {
    // The sign of the field hears the press before the text of it does, so a
    // press on the sign does not move the caret of the field.
    addHandler(UIElement.previewPointerDown, _previewPointerDown);
  }

  /// The sign that takes the text of the field away.
  static const String clearGlyph = '×';

  /// The room the sign of the field takes.
  static const double clearSize = 16;

  /// The room between the text of the field and the sign.
  static const double clearGap = 6;

  /// The color of the sign of the field.
  static const defaultClearColor = Color(0xFF6B6B70);

  /// The color of the sign of the field.
  ///
  /// The value holds the color of the sign in every state of the field, so a
  /// theme can tell how the sign looks under the pointer and under the focus.
  static const clearColorProperty = DuiProperty<SearchField, StateValue<Color>>(
    name: 'clearColor',
    defaultValue: StateValue.constant(defaultClearColor),
    affectsPaint: true,
  );

  final _searchHandlers = <void Function(SearchField field)>[];

  /// Adds a handler that runs when the text of the field changes.
  ///
  /// The handler runs after every change of the text, so a program searches
  /// while the person types.
  void addSearchHandler(void Function(SearchField field) handler) =>
      _searchHandlers.add(handler);

  /// Removes a handler that runs when the text of the field changes.
  void removeSearchHandler(void Function(SearchField field) handler) =>
      _searchHandlers.remove(handler);

  /// The color of the sign of the field.
  StateValue<Color> get clearColor => getValue(clearColorProperty);
  set clearColor(StateValue<Color> value) =>
      setValue(clearColorProperty, value);

  /// The color of the sign that fits the state of the field right now.
  Color get resolvedClearColor =>
      clearColor.resolve(state) ?? defaultClearColor;

  /// Takes the text of the field away.
  ///
  /// The change of the text reaches the handlers of the search, so a program
  /// hears about the clearing of the field as about any other change.
  void clear() {
    if (text.isEmpty) return;
    text = '';
    focus();
  }

  /// The room the sign takes at the end of the field.
  double get clearRoom => clearSize + clearGap;

  /// The area the sign of the field takes.
  ///
  /// The area is empty when the field holds no text: the sign appears with the
  /// text and takes no room of its own then.
  Rect get clearBounds {
    if (text.isEmpty) return Rect.zero;
    final area = textPart.bounds;
    if (area.width <= 0) return Rect.zero;
    return Rect.fromLTWH(
      area.right + clearGap,
      bounds.top + (bounds.height - clearSize) / 2,
      clearSize,
      clearSize,
    );
  }

  @override
  Size measureContentCore(Size availableSize) {
    final size = super.measureContentCore(availableSize);
    return Size(size.width + clearRoom, size.height);
  }

  @override
  Rect partRect(UIElement part, Rect contentRect) {
    final rect = super.partRect(part, contentRect);
    if (!identical(part, textPart)) return rect;
    // The sign of the field stands at the end of the text, so the text gives
    // the room of it away.
    return Rect.fromLTWH(
      rect.left,
      rect.top,
      rect.right - rect.left - clearRoom,
      rect.bottom - rect.top,
    );
  }

  @override
  void renderContentCore(DrawingContext context) {
    super.renderContentCore(context);
    final area = clearBounds;
    if (area.width <= 0) return;
    final layout = namedTextLayout(
      name: 'clear',
      text: clearGlyph,
      fontSize: fontSize,
      maxWidth: double.infinity,
    );
    if (layout.width <= 0) return;
    layout.draw(
      context,
      Point(
        area.left + (area.width - layout.width) / 2,
        area.top + (area.height - layout.height) / 2,
      ),
      paint: Paint(resolvedClearColor),
    );
  }

  @override
  void onDuiPropertyChanged<T>(
    DuiProperty<dynamic, T> property,
    T oldValue,
    T newValue,
  ) {
    super.onDuiPropertyChanged(property, oldValue, newValue);
    if (!identical(property, TextBox.textProperty)) return;
    for (final handler in List<void Function(SearchField field)>.of(
      _searchHandlers,
    )) {
      handler(this);
    }
  }

  @override
  bool handleExtraKey(KeyEventArgs args) {
    if (args.key == 'escape' && text.isNotEmpty) {
      clear();
      return true;
    }
    return super.handleExtraKey(args);
  }

  /// The pointer pressed the sign of the field.
  void _previewPointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    final area = clearBounds;
    if (area.width <= 0) return;
    if (!area.contains(args.position)) return;
    clear();
    args.handled = true;
  }

  @override
  void onUnmounted() {
    releaseTextLayout();
    super.onUnmounted();
  }

  @override
  void onDisposed() => releaseTextLayout();
}
