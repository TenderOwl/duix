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
import 'text_layout.dart';
import 'text_rendering.dart';
import 'text_span.dart';
import 'ui_element.dart';

/// A text whose parts have a look of their own.
///
/// The control shows a tree of spans: every span holds the text of its part
/// and the look of that part, so a text may be bold in one place, colored in
/// another and a link in a third.
///
/// A link is a span with a target: a click on it tells the control that the
/// link was opened, and the pointer stands over it as the hand.
final class RichText extends TemplatedControl with TextRendering {
  RichText({
    TextSpan span = const TextSpan(),
    double fontSize = 14,
    Color color = Colors.black,
    TextAlignment alignment = TextAlignment.start,
    Ellipsize ellipsize = Ellipsize.none,
    this.onLinkActivated,
  }) : _alignment = alignment,
       _parts = span.parts(),
       _text = span.plainText,
       super(templateProperty: templateProperty) {
    setValue(spanProperty, span);
    setValue(fontSizeProperty, fontSize);
    setValue(colorProperty, StateValue.constant(color));
    setValue(UIElement.ellipsizeProperty, ellipsize);
    addPropertyListener(_propertyChanged);
    addHandler(UIElement.pointerMove, _pointerMove);
  }

  static const templateProperty =
      DuiProperty<RichText, ControlTemplate<RichText>?>(
        name: 'template',
        defaultValue: null,
        affectsMeasure: true,
        affectsPaint: true,
      );

  /// The tree of the spans of the text.
  static const spanProperty = DuiProperty<RichText, TextSpan>(
    name: 'span',
    defaultValue: TextSpan(),
    affectsMeasure: true,
    affectsPaint: true,
  );

  static const fontSizeProperty = DuiProperty<RichText, double>(
    name: 'fontSize',
    defaultValue: 14,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the text of a label that rests.
  static const defaultColor = StateValue.constant(Colors.black);

  /// The color of the text of the control.
  static const colorProperty = DuiProperty<RichText, StateValue<Color>>(
    name: 'color',
    defaultValue: defaultColor,
    affectsPaint: true,
  );

  TextAlignment _alignment;
  List<TextSpanPart> _parts;
  String _text;

  /// The tree of the spans of the text.
  TextSpan get span => getValue(spanProperty);
  set span(TextSpan value) => setValue(spanProperty, value);

  double get fontSize => getValue(fontSizeProperty);
  set fontSize(double value) => setValue(fontSizeProperty, value);

  /// The color of the text of the control.
  ///
  /// The value holds the color of the text in every state of the control, so a
  /// theme can tell how the text looks under the pointer.
  StateValue<Color> get color => getValue(colorProperty);
  set color(StateValue<Color> value) => setValue(colorProperty, value);

  /// The color of the text that fits the state of the control right now.
  Color get resolvedColor =>
      color.resolve(state) ?? defaultColor.resolve(state) ?? Colors.black;

  TextAlignment get alignment => _alignment;
  set alignment(TextAlignment value) {
    if (_alignment == value) return;
    _alignment = value;
    invalidateMeasure();
  }

  /// The parts of the text of the span.
  ///
  /// The parts hold the text of the leaves of the tree of the spans and the
  /// look of that text.
  List<TextSpanPart> get parts => List<TextSpanPart>.unmodifiable(_parts);

  /// The text of the span.
  String get text => _text;

  /// The handler that hears about a click on a link.
  ///
  /// The handler gets the target of the link that was clicked.
  void Function(String href)? onLinkActivated;

  /// The target of the link under the point.
  ///
  /// The target is the one of the span that stands under the point, and it is
  /// null when the point stands outside of a link.
  String? linkAt(Point position) {
    if (_parts.isEmpty) return null;
    final layout = _layoutFor(bounds.width);
    final local = Point(position.x - bounds.left, position.y - bounds.top);
    final index = layout.spanAt(local);
    if (index < 0 || index >= _parts.length) return null;
    return _parts[index].href;
  }

  @override
  ControlTemplate<RichText>? get template =>
      super.template as ControlTemplate<RichText>?;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.label;

  @override
  String get semanticsName => text;

  @override
  Size measureContentCore(Size availableSize) {
    final layout = _layoutFor(availableSize.width);
    return Size(layout.width, layout.height);
  }

  @override
  void renderContentCore(DrawingContext context) {
    final layout = _layoutFor(bounds.width);
    drawTextInside(
      context,
      layout,
      position: Point(bounds.left, bounds.top),
      paint: Paint(resolvedColor),
    );
  }

  @override
  void onMounted() {
    invalidateMeasure();
  }

  @override
  void onUnmounted() {
    releaseTextLayout();
    invalidateMeasure();
  }

  @override
  void onDisposed() => releaseTextLayout();

  @override
  bool get handlesPointerPress => true;

  @override
  void onReleased(PointerEventArgs args) {
    final link = linkAt(args.position);
    if (link == null) return;
    onLinkActivated?.call(link);
    args.handled = true;
  }

  /// The tree of the spans changed.
  void _propertyChanged(PropertyChangedEvent event) {
    if (!identical(event.property, spanProperty)) return;
    final span = event.newValue as TextSpan;
    _parts = span.parts();
    _text = span.plainText;
  }

  void _pointerMove(Object sender, PointerEventArgs args) {
    final link = linkAt(args.position);
    if (link == null) {
      // The hand of a link reaches only the link, so the shape of the pointer
      // goes back to the shape of the text around it.
      clearLocalValue(UIElement.cursorProperty);
      return;
    }
    cursor = Cursor.pointer;
  }

  /// The layout of the text for the given room.
  TextLayout _layoutFor(double maxWidth) => textLayout(
    text: _text,
    fontSize: fontSize,
    maxWidth: maxWidth,
    alignment: alignment,
    spans: _layoutSpans,
  );

  /// The parts of the text as the backend of the window reads them.
  List<TextLayoutSpan> get _layoutSpans => _parts
      .map(
        (part) => TextLayoutSpan(
          start: part.start,
          end: part.end,
          bold: part.bold,
          italic: part.italic,
          underline: part.underline,
          strikethrough: part.strikethrough,
          color: part.color,
        ),
      )
      .toList(growable: false);
}
