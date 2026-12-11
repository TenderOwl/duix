import 'document.dart';
import 'document_block.dart';
import 'text_buffer.dart';
import 'text_embed.dart';
import 'text_style.dart';
import 'text_style_range.dart';
import 'text_tag.dart';

/// The way a program writes a document.
///
/// The builder keeps the text, the blocks and the tags of the document in
/// step, so a reader of a foreign format writes the document through the
/// builder and does not count the places of the text by hand.
///
/// ```dart
/// final builder = DocumentBuilder();
/// builder.openBlock(BlockTypes.heading, attributes: {'level': 1});
/// builder.write('Title');
/// builder.closeBlock();
/// final document = builder.build();
/// ```
final class DocumentBuilder {
  /// Creates a builder of a document.
  DocumentBuilder({TextTagTable? tagTable})
    : _tags = tagTable ?? TextTagTable();

  final StringBuffer _text = StringBuffer();
  final List<TextStyleRange> _ranges = <TextStyleRange>[];
  final List<TextEmbed> _embeds = <TextEmbed>[];
  final List<DocumentBlock> _blocks = <DocumentBlock>[];
  final List<_BlockFrame> _stack = <_BlockFrame>[];
  final List<String> _tagStack = <String>[];
  final TextTagTable _tags;
  int _embedCount = 0;

  /// The text that was written.
  String get text => _text.toString();

  /// Writes the text with the look that is open now.
  ///
  /// Every tag that is open at the moment keeps the piece of the text.
  void write(String text) {
    if (text.isEmpty) return;
    final start = _text.length;
    _text.write(text);
    for (final name in _tagStack) {
      _ranges.add(
        TextStyleRange(start: start, end: start + text.length, tag: name),
      );
    }
  }

  /// Writes the text with a look of its own.
  ///
  /// The look of the text is carried by the range of the text itself, so the
  /// text does not need a named tag for it. The tags that are open at the
  /// moment keep the piece of the text too.
  void writeStyled(String text, TextStyle style) {
    if (text.isEmpty) return;
    final start = _text.length;
    _text.write(text);
    for (final name in _tagStack) {
      _ranges.add(
        TextStyleRange(start: start, end: start + text.length, tag: name),
      );
    }
    if (style.isEmpty) return;
    _ranges.add(
      TextStyleRange(start: start, end: start + text.length, style: style),
    );
  }

  /// Opens a block. The blocks nest.
  ///
  /// The block begins after the line break that stands between the blocks.
  void openBlock(String type, {Map<String, Object?>? attributes}) {
    _writeBreak();
    final block = DocumentBlock(
      type: type,
      start: _text.length,
      end: _text.length,
      attributes: attributes,
    );
    _stack.add(_BlockFrame(block));
  }

  /// Closes the block that is open.
  ///
  /// The method does nothing when no block is open.
  void closeBlock() {
    if (_stack.isEmpty) return;
    final frame = _stack.removeLast();
    final block = frame.block;
    block.end = _text.length;
    if (_stack.isEmpty) {
      _blocks.add(block);
    } else {
      _stack.last.block.addChild(block);
    }
  }

  /// Opens a tag with its look.
  ///
  /// The tag is made when the table does not hold it yet.
  void pushTag(String name, TextStyle style) {
    if (!_tags.contains(name)) {
      _tags.add(TextTag(name, style));
    }
    _tagStack.add(name);
  }

  /// Closes the tag that is open.
  ///
  /// The method does nothing when no tag is open.
  void popTag() {
    if (_tagStack.isEmpty) return;
    _tagStack.removeLast();
  }

  /// Puts an object into the text.
  ///
  /// The sign of the object stands in the text in the place of the object.
  void insertEmbed({
    required String type,
    Map<String, Object?>? attributes,
    String? id,
  }) {
    final start = _text.length;
    _text.write(TextEmbed.objectCharacter);
    _embedCount++;
    _embeds.add(
      TextEmbed(
        id: id ?? 'embed-$_embedCount',
        type: type,
        start: start,
        end: start + 1,
        attributes: attributes,
      ),
    );
  }

  /// The document that was written.
  ///
  /// The blocks that are still open are closed before the document is made.
  Document build() {
    while (_stack.isNotEmpty) {
      closeBlock();
    }
    return Document(
      buffer: TextBuffer(text: _text.toString()),
      tagTable: _tags,
      blocks: _blocks,
      ranges: _ranges,
      embeds: _embeds,
    );
  }

  /// Writes the line break that stands between the blocks.
  void _writeBreak() {
    final text = _text.toString();
    if (text.isEmpty || text.endsWith('\n')) return;
    _text.write('\n');
  }
}

/// The block that is open.
final class _BlockFrame {
  _BlockFrame(this.block);

  final DocumentBlock block;
}
