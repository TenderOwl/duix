import 'dart:collection';

import 'document_block.dart';
import 'observable.dart';
import 'text_buffer.dart';
import 'text_embed.dart';
import 'text_iter.dart';
import 'text_mark.dart';
import 'text_style.dart';
import 'text_style_range.dart';
import 'text_tag.dart';
import 'undo_stack.dart';

/// The model of a document.
///
/// The document holds the text, the named looks, the named anchors, the
/// blocks and the objects. The text is the spine of the document, and
/// everything else is a range over it: a block, a piece of markup, an object,
/// a bookmark. The choice and the caret are ranges too.
///
/// The document keeps the ranges in step with the text: when the text
/// changes, every range moves with it, and the undo takes the ranges back
/// with the text.
final class Document extends ObservableObject {
  /// Creates a document.
  ///
  /// A document without a block of its own gets a paragraph that holds the
  /// whole text.
  Document({
    TextBuffer? buffer,
    TextTagTable? tagTable,
    TextMarkTable? markTable,
    List<DocumentBlock>? blocks,
    List<TextStyleRange>? ranges,
    List<TextEmbed>? embeds,
    Map<String, Object?>? attributes,
  }) : buffer = buffer ?? TextBuffer(),
       tagTable = tagTable ?? TextTagTable(),
       markTable = markTable ?? TextMarkTable(),
       _blocks = List<DocumentBlock>.of(blocks ?? const <DocumentBlock>[]),
       _ranges = List<TextStyleRange>.of(ranges ?? const <TextStyleRange>[]),
       _embeds = List<TextEmbed>.of(embeds ?? const <TextEmbed>[]),
       attributes = Map<String, Object?>.of(
         attributes ?? const <String, Object?>{},
       ) {
    this.buffer.addChangeListener(_onTextChanged);
    this.buffer.addPropertyListener(_onBufferChanged);
    this.tagTable.addPropertyListener(_onTagsChanged);
    this.markTable.addPropertyListener(_onMarksChanged);
    if (_blocks.isEmpty) {
      _blocks.add(
        DocumentBlock(
          type: BlockTypes.paragraph,
          start: 0,
          end: this.buffer.text.length,
        ),
      );
    }
  }

  /// The name of the property that changes when the text changes.
  static const textProperty = 'text';

  /// The name of the property that changes when the choice changes.
  static const selectionProperty = 'selection';

  /// The name of the property that changes when the blocks change.
  static const blocksProperty = 'blocks';

  /// The name of the property that changes when the ranges change.
  static const rangesProperty = 'ranges';

  /// The name of the property that changes when the objects change.
  static const embedsProperty = 'embeds';

  /// The name of the property that changes when the tags change.
  static const tagsProperty = 'tags';

  /// The name of the property that changes when the marks change.
  static const marksProperty = 'marks';

  /// The name of the tag that makes the text bold.
  static const String strongTag = 'strong';

  /// The name of the tag that makes the text slanted.
  static const String emphasisTag = 'emphasis';

  /// The name of the tag that makes the text underlined.
  static const String underlineTag = 'underline';

  /// The name of the tag that strikes the text through.
  static const String strikeTag = 'strike';

  /// The name of the tag that makes the text monospaced.
  static const String codeTag = 'code';

  /// The name of the tag that makes the text a link.
  static const String linkTag = 'link';

  /// The look of the tags of the toolkit.
  static final Map<String, TextStyle> tagLooks = <String, TextStyle>{
    strongTag: TextStyle(bold: true),
    emphasisTag: TextStyle(italic: true),
    underlineTag: TextStyle(underline: true),
    strikeTag: TextStyle(strikethrough: true),
    codeTag: TextStyle(fontFamily: 'monospace'),
  };

  /// The text of the document and the choice in it.
  final TextBuffer buffer;

  /// The named looks of the document.
  final TextTagTable tagTable;

  /// The named anchors of the document.
  final TextMarkTable markTable;

  /// The parts of the document that the toolkit does not know.
  ///
  /// The map keeps what a file of a document had in it besides the text, the
  /// blocks, the ranges, the embeds and the marks, so the file keeps the
  /// parts it does not know when it goes through the toolkit.
  Map<String, Object?> attributes;

  final List<DocumentBlock> _blocks;
  final List<TextStyleRange> _ranges;
  final List<TextEmbed> _embeds;

  /// The text of the document.
  String get text => buffer.text;

  /// The chosen part of the text.
  TextSelection get selection => buffer.selection;

  /// The place of the caret in the text.
  int get caretOffset => buffer.caretOffset;

  /// The blocks of the document.
  List<DocumentBlock> get blocks =>
      UnmodifiableListView<DocumentBlock>(_blocks);

  /// The ranges of the text that have a look of their own.
  List<TextStyleRange> get ranges =>
      UnmodifiableListView<TextStyleRange>(_ranges);

  /// The objects inside the text.
  List<TextEmbed> get embeds => UnmodifiableListView<TextEmbed>(_embeds);

  /// The place in the document.
  TextIter iterAt(int offset) => TextIter(this, offset);

  /// The look of the text at the place.
  ///
  /// The look of the tags comes first, and the look that the ranges carry by
  /// themselves comes on top of it, so the look of a piece of text does not
  /// depend on the order in which the ranges were made.
  TextStyle styleAt(int offset) {
    var style = TextStyle();
    for (final range in _ranges) {
      final name = range.tag;
      if (name == null || !range.covers(offset)) continue;
      final tag = tagTable.lookup(name);
      if (tag != null) style = style.merge(tag.style);
    }
    for (final range in _ranges) {
      if (range.tag != null || !range.covers(offset)) continue;
      style = style.merge(range.style);
    }
    return style;
  }

  /// The tags that hold the place.
  List<TextTag> tagsAt(int offset) {
    final result = <TextTag>[];
    for (final range in _ranges) {
      final name = range.tag;
      if (name == null || !range.covers(offset)) continue;
      final tag = tagTable.lookup(name);
      if (tag != null) result.add(tag);
    }
    return result;
  }

  /// The block that holds the place.
  DocumentBlock? blockAt(int offset) {
    for (final block in _blocks) {
      if (offset < block.start || offset > block.end) continue;
      return _childAt(block, offset) ?? block;
    }
    return null;
  }

  /// The object that stands at the place.
  TextEmbed? embedAt(int offset) {
    for (final embed in _embeds) {
      if (embed.start <= offset && offset < embed.end) return embed;
    }
    return null;
  }

  /// The object with the given name, if the document has one.
  TextEmbed? embedById(String id) {
    for (final embed in _embeds) {
      if (embed.id == id) return embed;
    }
    return null;
  }

  /// The marks that stand at the place.
  List<TextMark> marksAt(int offset) {
    final result = <TextMark>[];
    for (final mark in markTable.marks) {
      if (mark.offset == offset) result.add(mark);
    }
    return result;
  }

  /// Adds the look of the tag to the range of the text.
  ///
  /// The tag is made when the table does not hold it yet, and the tag of the
  /// toolkit comes with its look: the tag `strong` is bold, the tag
  /// `emphasis` is slanted, the tag `code` is monospaced. The ranges of the
  /// tag that lie inside the range are taken away, so the tag stands in the
  /// range once and not many times.
  void applyTag(String name, int start, int end) {
    _validateRange(start, end);
    if (!tagTable.contains(name)) {
      tagTable.add(TextTag(name, tagLooks[name] ?? TextStyle()));
    }
    _changeMarkup(() {
      _ranges.removeWhere(
        (range) => range.tag == name && _isInside(range, start, end),
      );
      _ranges.add(TextStyleRange(start: start, end: end, tag: name));
    });
  }

  /// Takes the tag away from the range of the text.
  void removeTag(String name, int start, int end) {
    _validateRange(start, end);
    _changeMarkup(() {
      _ranges.removeWhere(
        (range) => range.tag == name && _isInside(range, start, end),
      );
    });
  }

  /// Adds the look to the range of the text.
  ///
  /// The ranges that carry a look of their own and lie inside the range are
  /// taken away, so the look stands in the range once. The tags of the text
  /// stay, and the look of this range comes on top of them.
  void applyStyle(TextStyle style, int start, int end) {
    _validateRange(start, end);
    _changeMarkup(() {
      _ranges.removeWhere(
        (range) => range.tag == null && _isInside(range, start, end),
      );
      _ranges.add(TextStyleRange(start: start, end: end, style: style));
    });
  }

  /// Takes the look of the range of the text away.
  ///
  /// The tags of the text stay: only the look that the ranges carry by
  /// themselves is taken away.
  void removeStyle(int start, int end) {
    _validateRange(start, end);
    _changeMarkup(() {
      _ranges.removeWhere(
        (range) => range.tag == null && _isInside(range, start, end),
      );
    });
  }

  /// Adds the tag to the chosen text, or takes it away when the text has it.
  ///
  /// The chosen text that is a caret takes the tag for the text that comes
  /// after it: the tag waits at the caret, the way the mark waits in an
  /// editor of a code. The letters that come there take the tag with them.
  void toggleTag(String name) {
    final range = selection;
    if (range.isCollapsed) {
      _toggleTagAt(name, range.extentOffset);
      return;
    }
    if (isTagActive(name)) {
      removeTag(name, range.start, range.end);
      return;
    }
    applyTag(name, range.start, range.end);
  }

  /// Whether the tag holds the chosen text.
  ///
  /// The chosen text that is a caret knows the tag that waits at it, so a
  /// button of the program may show the state of the command.
  bool isTagActive(String name) {
    final range = selection;
    if (range.isCollapsed) {
      return _waitingRangeAt(name, range.extentOffset) != null;
    }
    for (final item in _ranges) {
      if (item.tag != name) continue;
      if (item.start <= range.start && item.end >= range.end) return true;
    }
    return false;
  }

  /// Takes the markup away from the chosen text.
  ///
  /// The tags of the chosen text and the look of its ranges go away, and the
  /// kind of the block stays as it is.
  void removeMarkup() {
    final range = selection;
    _changeMarkup(() {
      _ranges.removeWhere(
        (item) => item.start >= range.start && item.end <= range.end,
      );
    });
  }

  /// Makes the chosen block a heading of the level.
  ///
  /// The level of zero makes the block a paragraph again.
  void setHeadingLevel(int level) {
    final blocks = _blocksOfSelection();
    if (blocks.isEmpty) return;
    _changeMarkup(() {
      for (final block in blocks) {
        if (level <= 0) {
          block.type = BlockTypes.paragraph;
          block.attributes = const <String, Object?>{};
          continue;
        }
        block.type = BlockTypes.heading;
        block.attributes = Map<String, Object?>.unmodifiable(<String, Object?>{
          'level': level,
        });
      }
    });
  }

  /// Makes the chosen block a quote, or a paragraph when it is a quote.
  void toggleQuote() {
    final blocks = _blocksOfSelection();
    if (blocks.isEmpty) return;
    final isQuote = blocks.every((block) => block.type == BlockTypes.quote);
    _changeMarkup(() {
      for (final block in blocks) {
        block.type = isQuote ? BlockTypes.paragraph : BlockTypes.quote;
        block.attributes = const <String, Object?>{};
      }
    });
  }

  /// Makes the chosen block an item of a list, or a paragraph when it is one.
  ///
  /// The [ordered] tells whether the list counts its items or not.
  void toggleList({bool ordered = false}) {
    final blocks = _blocksOfSelection();
    if (blocks.isEmpty) return;
    final isList = blocks.every(
      (block) =>
          block.type == BlockTypes.listItem &&
          block.attributes['ordered'] == ordered,
    );
    _changeMarkup(() {
      for (final block in blocks) {
        if (isList) {
          block.type = BlockTypes.paragraph;
          block.attributes = const <String, Object?>{};
          continue;
        }
        block.type = BlockTypes.listItem;
        block.attributes = Map<String, Object?>.unmodifiable(<String, Object?>{
          'ordered': ordered,
        });
      }
    });
  }

  /// The kind of the block that holds the chosen text.
  String? get currentBlockType {
    final blocks = _blocksOfSelection();
    if (blocks.isEmpty) return null;
    return blocks.first.type;
  }

  /// The attributes of the block that holds the chosen text.
  Map<String, Object?> get currentBlockAttributes {
    final blocks = _blocksOfSelection();
    if (blocks.isEmpty) return const <String, Object?>{};
    return blocks.first.attributes;
  }

  /// The level of the heading that holds the chosen text.
  ///
  /// The level is zero when the chosen text is not a heading.
  int get currentHeadingLevel {
    final blocks = _blocksOfSelection();
    if (blocks.isEmpty) return 0;
    final block = blocks.first;
    if (block.type != BlockTypes.heading) return 0;
    final level = block.attributes['level'];
    return level is int ? level : 1;
  }

  /// Puts the block into the document.
  void insertBlock(DocumentBlock block) {
    _changeMarkup(() {
      _blocks.add(block);
    });
  }

  /// Takes the block out of the document.
  void removeBlock(DocumentBlock block) {
    _changeMarkup(() {
      _blocks.remove(block);
    });
  }

  /// Changes the kind of the block.
  void setBlockType(
    DocumentBlock block,
    String type, {
    Map<String, Object?>? attributes,
  }) {
    _changeMarkup(() {
      block.type = type;
      if (attributes != null) {
        block.attributes = Map<String, Object?>.unmodifiable(attributes);
      }
    });
  }

  /// Splits the block into two at the place.
  ///
  /// The first block holds the text from its start to the place, and the
  /// second block holds the text from [secondStart] to the end of the first
  /// one. The [secondStart] is the place behind the line break that stands
  /// between the blocks. The second block stands right after the first one and
  /// keeps its kind and its attributes.
  void splitBlock(DocumentBlock block, int offset, {int? secondStart}) {
    _changeMarkup(() {
      final second = DocumentBlock(
        type: block.type,
        start: secondStart ?? offset,
        end: block.end,
        attributes: block.attributes,
      );
      block.end = offset;
      final index = _blocks.indexOf(block);
      if (index < 0) {
        _blocks.add(second);
        return;
      }
      _blocks.insert(index + 1, second);
    });
  }

  /// Puts the object into the document.
  void insertEmbed(TextEmbed embed) {
    _changeMarkup(() {
      _embeds.add(embed);
    });
  }

  /// Takes the object out of the document.
  void removeEmbed(String id) {
    _changeMarkup(() {
      _embeds.removeWhere((embed) => embed.id == id);
    });
  }

  /// Puts an object into the text of the document at the given place.
  ///
  /// The object takes a sign in the text, and the sign keeps the offsets of
  /// the text and of the ranges true. The sign of the object is a step of the
  /// undo of its own, and the object is a step after it, so a person takes
  /// both back in the order they were made. The method returns the name of
  /// the object.
  String insertEmbedAt(
    int offset, {
    required String type,
    String? id,
    Map<String, Object?>? attributes,
  }) {
    if (offset < 0 || offset > buffer.text.length) {
      throw RangeError.range(offset, 0, buffer.text.length, 'offset');
    }
    final name = id ?? _nextEmbedName();
    buffer.replaceRange(
      offset,
      offset,
      TextEmbed.objectCharacter,
      mergeable: false,
    );
    insertEmbed(
      TextEmbed(
        id: name,
        type: type,
        start: offset,
        end: offset + TextEmbed.objectCharacter.length,
        attributes: attributes,
      ),
    );
    return name;
  }

  /// Takes the object out of the document and takes its sign out of the text.
  ///
  /// The sign of the object goes out of the text with the object. The method
  /// returns whether an object was taken out.
  bool removeEmbedAt(String id) {
    final embed = embedById(id);
    if (embed == null) return false;
    removeEmbed(id);
    buffer.replaceRange(embed.start, embed.end, '', mergeable: false);
    return true;
  }

  /// The name of an object that the document does not have yet.
  String _nextEmbedName() {
    var index = _embeds.length + 1;
    var name = 'embed-$index';
    while (_embeds.any((embed) => embed.id == name)) {
      index++;
      name = 'embed-$index';
    }
    return name;
  }

  /// Whether the last change can be taken back.
  bool get canUndo => buffer.canUndo;

  /// Whether the last change that was taken back can be returned.
  bool get canRedo => buffer.canRedo;

  /// Takes the last change back.
  ///
  /// The method returns whether a change was taken back: the document keeps
  /// quiet when there is nothing to take back.
  bool undo() => buffer.undo();

  /// Returns the last change that was taken back.
  bool redo() => buffer.redo();

  /// The stack of the changes of the document.
  UndoStack get undoStack => buffer.undoStack;

  /// Stops hearing about the text of the document.
  void dispose() {
    buffer.removeChangeListener(_onTextChanged);
    buffer.removePropertyListener(_onBufferChanged);
    tagTable.removePropertyListener(_onTagsChanged);
    markTable.removePropertyListener(_onMarksChanged);
  }

  /// Whether the range lies inside the other range.
  static bool _isInside(TextStyleRange range, int start, int end) =>
      range.start >= start && range.end <= end;

  /// The range that waits at the place with the tag.
  ///
  /// The range is empty: it holds no text, and it takes the letters that come
  /// at its place.
  TextStyleRange? _waitingRangeAt(String name, int offset) {
    for (final range in _ranges) {
      if (range.tag != name) continue;
      if (range.start != offset || range.end != offset) continue;
      return range;
    }
    return null;
  }

  /// Adds the tag at the place of the caret, or takes it away.
  void _toggleTagAt(String name, int offset) {
    final waiting = _waitingRangeAt(name, offset);
    if (waiting != null) {
      _changeMarkup(() {
        _ranges.remove(waiting);
      });
      return;
    }
    if (!tagTable.contains(name)) {
      tagTable.add(TextTag(name, tagLooks[name] ?? TextStyle()));
    }
    _changeMarkup(() {
      _ranges.add(TextStyleRange(start: offset, end: offset, tag: name));
    });
  }

  /// The blocks that hold the chosen text.
  List<DocumentBlock> _blocksOfSelection() {
    final range = selection;
    final result = <DocumentBlock>[];
    if (range.isCollapsed) {
      final offset = range.extentOffset;
      for (final block in _blocks) {
        if (block.start <= offset && offset < block.end) {
          result.add(block);
          return result;
        }
      }
      for (final block in _blocks) {
        if (block.end == offset) {
          result.add(block);
          return result;
        }
      }
      return result;
    }
    for (final block in _blocks) {
      if (block.start >= range.end || block.end <= range.start) continue;
      result.add(block);
    }
    return result;
  }

  void _validateRange(int start, int end) {
    if (start < 0 || end > buffer.text.length || start > end) {
      throw RangeError.range(
        start,
        0,
        buffer.text.length,
        'start',
        'The range $start..$end is not in the text.',
      );
    }
  }

  /// The block inside the block that holds the place.
  static DocumentBlock? _childAt(DocumentBlock block, int offset) {
    for (final child in block.children) {
      if (offset < child.start || offset > child.end) continue;
      return _childAt(child, offset) ?? child;
    }
    return null;
  }

  /// Makes a change of the markup and puts it on the stack of the undo.
  void _changeMarkup(void Function() action) {
    final before = _markupState();
    action();
    final after = _markupState();
    buffer.pushUndo(_MarkupRecord(this, before, after));
    _notifyMarkupChanged();
  }

  /// The state of the markup of the document.
  _MarkupState _markupState() => _MarkupState(
    blocks: _blocks.map(_BlockState.of).toList(),
    ranges: _ranges.map(_RangeState.of).toList(),
    embeds: _embeds.map(_EmbedState.of).toList(),
  );

  /// Puts the state of the markup back.
  void _restoreMarkup(_MarkupState state) {
    _blocks
      ..clear()
      ..addAll(state.blocks.map((block) => block.toBlock()));
    _ranges
      ..clear()
      ..addAll(state.ranges.map((range) => range.toRange()));
    _embeds
      ..clear()
      ..addAll(state.embeds.map((embed) => embed.toEmbed()));
    _notifyMarkupChanged();
  }

  void _notifyMarkupChanged() {
    notifyPropertyChanged(blocksProperty, null, _blocks);
    notifyPropertyChanged(rangesProperty, null, _ranges);
    notifyPropertyChanged(embedsProperty, null, _embeds);
  }

  void _onBufferChanged(PropertyChangedEvent event) {
    if (event.property == TextBuffer.textProperty) {
      notifyPropertyChanged(textProperty, event.oldValue, event.newValue);
    } else if (event.property == TextBuffer.selectionProperty) {
      notifyPropertyChanged(selectionProperty, event.oldValue, event.newValue);
    }
  }

  void _onTagsChanged(PropertyChangedEvent event) {
    notifyPropertyChanged(tagsProperty, event.oldValue, event.newValue);
  }

  void _onMarksChanged(PropertyChangedEvent event) {
    notifyPropertyChanged(marksProperty, event.oldValue, event.newValue);
  }

  /// Moves the ranges of the document along with the text.
  void _onTextChanged(TextBufferChange change) {
    // The text from the start of the change to the end of it was replaced
    // by the text that came. The change that was taken back says the same:
    // the text that came then goes away, and the text that went comes back.
    final changeStart = change.start;
    final changeEnd = change.end;
    final added = change.inserted.length;

    for (final range in _ranges) {
      final shifted = _shift(
        range.start,
        range.end,
        changeStart,
        changeEnd,
        added,
        leftGravity: true,
        rightGravity: false,
      );
      range.start = shifted.$1;
      range.end = shifted.$2;
    }

    for (final embed in _embeds) {
      final shifted = _shift(
        embed.start,
        embed.end,
        changeStart,
        changeEnd,
        added,
        leftGravity: false,
        rightGravity: false,
      );
      embed.start = shifted.$1;
      embed.end = shifted.$2;
    }

    _shiftBlocks(_blocks, changeStart, changeEnd, added);

    for (final mark in markTable.marks) {
      mark.offset = _shiftMark(
        mark.offset,
        changeStart,
        changeEnd,
        added,
        mark.leftGravity,
      );
    }

    _notifyMarkupChanged();
  }

  /// Moves the blocks of the document along with the text.
  static void _shiftBlocks(
    List<DocumentBlock> blocks,
    int changeStart,
    int changeEnd,
    int added,
  ) {
    for (final block in blocks) {
      final shifted = _shift(
        block.start,
        block.end,
        changeStart,
        changeEnd,
        added,
        leftGravity: true,
        rightGravity: true,
      );
      block.start = shifted.$1;
      block.end = shifted.$2;
      _shiftBlocks(block.children, changeStart, changeEnd, added);
    }
  }

  /// Moves a range along with the text.
  ///
  /// The text was written at [changeStart] or it replaced the text from
  /// [changeStart] to [changeEnd]. The [leftGravity] tells whether the text
  /// that was written at the start of the range joins the range, and the
  /// [rightGravity] tells whether the text that was written at the end of the
  /// range joins it.
  static (int, int) _shift(
    int start,
    int end,
    int changeStart,
    int changeEnd,
    int added, {
    required bool leftGravity,
    required bool rightGravity,
  }) {
    if (changeStart == changeEnd) {
      // The text was written at one place.
      if (changeStart < start) return (start + added, end + added);
      if (changeStart > end) return (start, end);
      if (changeStart == start) {
        return leftGravity
            ? (start, end + added)
            : (start + added, end + added);
      }
      if (changeStart == end) {
        return rightGravity ? (start, end + added) : (start, end);
      }
      return (start, end + added);
    }
    final delta = added - (changeEnd - changeStart);
    if (end <= changeStart) return (start, end);
    if (start >= changeEnd) return (start + delta, end + delta);
    final newStart = start < changeStart ? start : changeStart;
    final newEnd = end > changeEnd ? end + delta : changeStart + added;
    return (newStart, newEnd);
  }

  /// Moves a mark along with the text.
  static int _shiftMark(
    int offset,
    int changeStart,
    int changeEnd,
    int added,
    bool leftGravity,
  ) {
    if (changeStart == changeEnd) {
      if (offset < changeStart) return offset;
      if (offset > changeStart) return offset + added;
      return leftGravity ? offset : offset + added;
    }
    if (offset < changeStart) return offset;
    if (offset >= changeEnd) {
      return offset + (added - (changeEnd - changeStart));
    }
    return changeStart;
  }
}

/// The state of the markup of a document, kept for the undo.
final class _MarkupState {
  const _MarkupState({
    required this.blocks,
    required this.ranges,
    required this.embeds,
  });

  final List<_BlockState> blocks;
  final List<_RangeState> ranges;
  final List<_EmbedState> embeds;
}

/// The record of a change of the markup of a document.
final class _MarkupRecord extends UndoRecord {
  _MarkupRecord(this._document, this._before, this._after);

  final Document _document;
  final _MarkupState _before;
  final _MarkupState _after;

  @override
  void undo() => _document._restoreMarkup(_before);

  @override
  void redo() => _document._restoreMarkup(_after);
}

/// The state of a block, kept for the undo.
final class _BlockState {
  const _BlockState(
    this.type,
    this.start,
    this.end,
    this.attributes,
    this.children,
  );

  factory _BlockState.of(DocumentBlock block) => _BlockState(
    block.type,
    block.start,
    block.end,
    Map<String, Object?>.unmodifiable(block.attributes),
    block.children.map(_BlockState.of).toList(),
  );

  final String type;
  final int start;
  final int end;
  final Map<String, Object?> attributes;
  final List<_BlockState> children;

  DocumentBlock toBlock() => DocumentBlock(
    type: type,
    start: start,
    end: end,
    attributes: attributes,
    children: children.map((child) => child.toBlock()).toList(),
  );
}

/// The state of a range, kept for the undo.
final class _RangeState {
  const _RangeState(this.start, this.end, this.tag, this.style);

  factory _RangeState.of(TextStyleRange range) =>
      _RangeState(range.start, range.end, range.tag, range.style);

  final int start;
  final int end;
  final String? tag;
  final TextStyle style;

  TextStyleRange toRange() =>
      TextStyleRange(start: start, end: end, tag: tag, style: style);
}

/// The state of an object, kept for the undo.
final class _EmbedState {
  const _EmbedState(this.id, this.type, this.start, this.end, this.attributes);

  factory _EmbedState.of(TextEmbed embed) => _EmbedState(
    embed.id,
    embed.type,
    embed.start,
    embed.end,
    Map<String, Object?>.unmodifiable(embed.attributes),
  );

  final String id;
  final String type;
  final int start;
  final int end;
  final Map<String, Object?> attributes;

  TextEmbed toEmbed() => TextEmbed(
    id: id,
    type: type,
    start: start,
    end: end,
    attributes: attributes,
  );
}
