import 'document.dart';
import 'document_block.dart';
import 'text_mark.dart';
import 'text_style.dart';
import 'text_tag.dart';

/// A place in a document.
///
/// The iter is immutable, so it stays true while the text changes, and a
/// program may keep it and ask again later.
final class TextIter {
  /// Creates a place in the document.
  const TextIter(this.document, this.offset);

  /// The document of the place.
  final Document document;

  /// The offset of the place in the text.
  final int offset;

  /// The character at the place, or an empty string at the end of the text.
  String get char {
    final text = document.text;
    if (offset < 0 || offset >= text.length) return '';
    return text[offset];
  }

  /// The text of the [count] characters that come after the place.
  String slice(int count) {
    if (count <= 0) return '';
    final text = document.text;
    final start = offset.clamp(0, text.length);
    final end = (offset + count).clamp(0, text.length);
    return text.substring(start, end);
  }

  /// The block that holds the place.
  DocumentBlock? get block => document.blockAt(offset);

  /// The look of the text at the place.
  TextStyle get style => document.styleAt(offset);

  /// The tags that hold the place.
  List<TextTag> get tags => document.tagsAt(offset);

  /// The marks that stand at the place.
  List<TextMark> get marks => document.marksAt(offset);

  /// Whether the place is at the start of the text.
  bool get isAtStart => offset <= 0;

  /// Whether the place is at the end of the text.
  bool get isAtEnd => offset >= document.text.length;

  /// The place [count] characters ahead.
  ///
  /// A pair of a surrogate goes as one character, so the place never stands
  /// in the middle of a letter.
  TextIter forward([int count = 1]) {
    final text = document.text;
    var current = offset;
    for (var step = 0; step < count && current < text.length; step++) {
      current += _isPair(text, current) ? 2 : 1;
    }
    return TextIter(document, current);
  }

  /// The place [count] characters back.
  TextIter backward([int count = 1]) {
    final text = document.text;
    var current = offset;
    for (var step = 0; step < count && current > 0; step++) {
      current -= _isPairBefore(text, current) ? 2 : 1;
    }
    return TextIter(document, current);
  }

  /// The place at the offset.
  TextIter seek(int newOffset) =>
      TextIter(document, newOffset.clamp(0, document.text.length));

  /// Whether the character at the offset and the one after it are a pair of
  /// a surrogate.
  static bool _isPair(String text, int offset) =>
      offset >= 0 &&
      offset + 1 < text.length &&
      _isHighSurrogate(text.codeUnitAt(offset)) &&
      _isLowSurrogate(text.codeUnitAt(offset + 1));

  /// Whether the pair of a surrogate ends at the offset.
  static bool _isPairBefore(String text, int offset) =>
      offset >= 2 &&
      _isLowSurrogate(text.codeUnitAt(offset - 1)) &&
      _isHighSurrogate(text.codeUnitAt(offset - 2));

  static bool _isHighSurrogate(int codeUnit) =>
      codeUnit >= 0xD800 && codeUnit <= 0xDBFF;

  static bool _isLowSurrogate(int codeUnit) =>
      codeUnit >= 0xDC00 && codeUnit <= 0xDFFF;

  @override
  String toString() => 'TextIter($offset)';
}
