import 'control_look.dart';
import 'control_template.dart';
import 'geometry.dart';
import 'properties.dart';
import 'scale.dart';
import 'size_request.dart';
import 'state_value.dart';
import 'text_editor.dart';
import 'text_layout.dart';

/// A control that edits a single line of text.
///
/// The text of the field is a part of the control: the control owns the text
/// and draws it, a template only places the part. The text therefore survives
/// every template.
///
/// The line is not wrapped: a long text is scrolled horizontally, and the
/// offset of the scroll is counted from the start of the text.
class TextBox extends TextEditor with ControlLookMixin<TextBox> {
  TextBox({
    super.text,
    super.fontSize,
    super.fontFamily,
    super.color,
    super.background,
    super.selectionColor,
    super.caretColor,
    super.compositionColor,
    super.compositionUnderlineColor,
    super.cornerRadius,
    super.borderColor,
    super.borderWidth,
    super.padding,
  }) : super(
         textProperty: textProperty,
         fontSizeProperty: fontSizeProperty,
         fontFamilyProperty: fontFamilyProperty,
         colorProperty: colorProperty,
         backgroundProperty: backgroundProperty,
         selectionColorProperty: selectionColorProperty,
         caretColorProperty: caretColorProperty,
         compositionColorProperty: compositionColorProperty,
         compositionUnderlineColorProperty: compositionUnderlineColorProperty,
         cornerRadiusProperty: cornerRadiusProperty,
         borderColorProperty: borderColorProperty,
         borderWidthProperty: borderWidthProperty,
         paddingProperty: paddingProperty,
         templateProperty: templateProperty,
       );

  static const templateProperty =
      DuiProperty<TextBox, ControlTemplate<TextBox>?>(
        name: 'template',
        defaultValue: null,
        affectsMeasure: true,
        affectsPaint: true,
      );

  static const textProperty = DuiProperty<TextBox, String>(
    name: 'text',
    defaultValue: '',
    affectsMeasure: true,
    affectsPaint: true,
  );
  static const fontSizeProperty = DuiProperty<TextBox, double>(
    name: 'fontSize',
    defaultValue: 14,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The family of the font of the text of the field.
  ///
  /// The family names the font of the text, and the system falls back to the
  /// font of its own when it has no font of that family.
  static const fontFamilyProperty = DuiProperty<TextBox, String?>(
    name: 'fontFamily',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the text of the field.
  ///
  /// The value holds the color of the text in every state of the field, so a
  /// theme can tell how the text looks under the pointer and under the focus.
  static const colorProperty = DuiProperty<TextBox, StateValue<Color>>(
    name: 'color',
    defaultValue: TextEditor.defaultColor,
    affectsPaint: true,
  );

  /// The background of the field.
  static const backgroundProperty = DuiProperty<TextBox, StateValue<Color>>(
    name: 'background',
    defaultValue: TextEditor.defaultBackground,
    affectsPaint: true,
  );

  /// The color of the selected text.
  static const selectionColorProperty = DuiProperty<TextBox, StateValue<Color>>(
    name: 'selectionColor',
    defaultValue: TextEditor.defaultSelectionColor,
    affectsPaint: true,
  );

  /// The color of the caret.
  static const caretColorProperty = DuiProperty<TextBox, StateValue<Color>>(
    name: 'caretColor',
    defaultValue: TextEditor.defaultCaretColor,
    affectsPaint: true,
  );

  /// The color of the text that the input method composes.
  static const compositionColorProperty =
      DuiProperty<TextBox, StateValue<Color>>(
        name: 'compositionColor',
        defaultValue: TextEditor.defaultCompositionColor,
        affectsPaint: true,
      );

  /// The color of the underline under the composed text.
  static const compositionUnderlineColorProperty =
      DuiProperty<TextBox, StateValue<Color>>(
        name: 'compositionUnderlineColor',
        defaultValue: TextEditor.defaultCompositionUnderlineColor,
        affectsPaint: true,
      );

  /// The radius of the corners of the field.
  ///
  /// The corners of the field are square without a radius, and a theme gives
  /// the field the rounded corners of its own style.
  static const cornerRadiusProperty = DuiProperty<TextBox, double>(
    name: 'cornerRadius',
    defaultValue: TextEditor.defaultCornerRadius,
    affectsPaint: true,
  );

  /// The color of the outline of the field.
  ///
  /// The value holds the color of the outline in every state of the field, so
  /// a theme can tell how the frame of the field looks under the pointer and
  /// under the focus.
  static const borderColorProperty = DuiProperty<TextBox, StateValue<Color>>(
    name: 'borderColor',
    defaultValue: TextEditor.defaultBorderColor,
    affectsPaint: true,
  );

  /// The width of the outline of the field.
  ///
  /// The outline of the field is not seen without a width, and a theme gives
  /// the field the frame of its own style.
  static const borderWidthProperty = DuiProperty<TextBox, double>(
    name: 'borderWidth',
    defaultValue: TextEditor.defaultBorderWidth,
    affectsPaint: true,
  );

  /// The room around the text of the field.
  ///
  /// A theme that holds a scale gives the field the steps of its own grid
  /// here.
  static const paddingProperty = DuiProperty<TextBox, EdgeInsets>(
    name: 'padding',
    defaultValue: TextEditor.defaultPadding,
    affectsMeasure: true,
    scale: ScaleKind.spacing,
  );

  /// Smallest width the control reports so an empty field stays visible.
  static const double _minimumWidth = 80;

  /// Smallest height the control reports for a single line of text.
  static const double _minimumHeight = 30;

  double _horizontalScrollOffset = 0;

  /// The template of the text box.
  ///
  /// The template owns the look of the field: it places the part with the
  /// text and draws the frame around it. The text itself stays with the
  /// control.
  @override
  ControlTemplate<TextBox>? get template =>
      super.template as ControlTemplate<TextBox>?;

  @override
  double get horizontalScrollOffset => _horizontalScrollOffset;

  @override
  double layoutWidthFor(Size availableSize) => double.infinity;

  @override
  void ensureCaretVisible([TextLayout? layout]) {
    final viewport = textPart.bounds.width;
    if (viewport <= 0) {
      _horizontalScrollOffset = 0;
      return;
    }

    final displayText = this.displayText;
    var targetOffset = caretOffset;
    if (hasComposition) {
      final active = compositionSelection;
      targetOffset =
          selection.start +
          (active == null ? compositionText.length : active.end);
    }
    final resolved = layout ?? layoutForRender(displayText);
    final textWidth = resolved.width;
    final caret = resolved.caretRect(targetOffset).left;
    // The scroll offset is counted from the start of the text, so the caret
    // is measured from the same edge.
    final caretX = isRightToLeft ? textWidth - caret : caret;
    var nextOffset = _horizontalScrollOffset;
    if (caretX < nextOffset) {
      nextOffset = caretX;
    } else if (caretX > nextOffset + viewport - 1) {
      nextOffset = caretX - viewport + 1;
    }
    final contentWidth = textWidth > caretX ? textWidth : caretX.toDouble();
    final maximumOffset = contentWidth > viewport
        ? contentWidth - viewport + 1
        : 0.0;
    _horizontalScrollOffset = nextOffset.clamp(0.0, maximumOffset);
  }

  /// The look of the field of the text box.
  ///
  /// The look says how the theme paints the body: the gradient of the fill,
  /// the shine on it and the shadow under it.
  static const lookProperty = DuiProperty<TextBox, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: StateValue.constant(ControlLook()),
    affectsPaint: true,
  );

  @override
  DuiProperty<TextBox, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;

  @override
  SizeRequest measureRequest(Size availableSize) => SizeRequest(
    minimum: const Size(_minimumWidth, _minimumHeight),
    natural: measureCore(availableSize),
  );
}
