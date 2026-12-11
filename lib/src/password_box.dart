import 'text_box.dart';

/// A field that hides its text.
///
/// The control follows the field of GTK that hides its text: the field shows a
/// mask instead of the characters, and the caret and the choice stand where
/// the characters stand. The text itself stays in the control, so a program
/// reads it as the text of any other field, and the mask never reaches the
/// tree of the semantics, so the text of the field does not reach a screen
/// reader either.
class PasswordBox extends TextBox {
  PasswordBox({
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
    String? mask = defaultMask,
  }) : _mask = mask;

  /// The character that hides the text of the field.
  static const String defaultMask = '•';

  String? _mask;

  /// The character that hides the text of the field.
  ///
  /// The field shows the mask instead of every character of the text. A null
  /// mask shows the text as it is.
  String? get mask => _mask;
  set mask(String? value) {
    if (_mask == value) return;
    _mask = value;
    invalidateMeasure();
  }

  @override
  String? get maskCharacter => mask;

  @override
  String get semanticsValue {
    final character = maskCharacter;
    if (character == null) return text;
    return character * text.length;
  }
}
