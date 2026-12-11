import 'text_style_range.dart';

/// The look of the parts of a text of a program.
///
/// A highlighter is a derived layer: it is computed from the text of a block
/// and it is thrown away. The document does not know that the syntax of the
/// text is highlighted, and the highlight never reaches the file of the
/// document and never goes to the stack of the undo.
abstract class SyntaxHighlighter {
  /// The name of the language, as the attribute of a code block holds it.
  String get language;

  /// The look of the parts of the text.
  ///
  /// The offsets of the ranges are the offsets of the text that was given,
  /// and the ranges may lie on top of each other: the control resolves them
  /// into the pieces of the text that have a look of their own.
  List<TextStyleRange> highlight(String text);
}
