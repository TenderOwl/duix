import 'dart:collection';

/// The kinds of a block that the toolkit knows.
///
/// A program may use any other kind: the kind that the toolkit does not know
/// is kept as it is and written back to the file unchanged.
final class BlockTypes {
  /// A piece of a text.
  static const paragraph = 'paragraph';

  /// A piece of a text with a title.
  static const heading = 'heading';

  /// A piece of a text that holds code.
  static const code = 'code';

  /// A piece of a text that stands for a speech of somebody.
  static const quote = 'quote';

  /// An item of a list.
  static const listItem = 'list-item';

  /// A table of cells.
  static const table = 'table';

  /// A line that stands between two pieces of a text.
  static const divider = 'divider';
}

/// A piece of a document with a kind.
///
/// The block holds the text from [start] to [end] and the attributes that its
/// kind cannot say by itself: the level of a heading, the list and the depth
/// of an item, the language of a piece of code.
final class DocumentBlock {
  /// Creates a block of the document.
  DocumentBlock({
    required this.type,
    required this.start,
    required this.end,
    Map<String, Object?>? attributes,
    List<DocumentBlock>? children,
  }) : attributes = Map.unmodifiable(attributes ?? const <String, Object?>{}),
       _children = List<DocumentBlock>.of(children ?? const <DocumentBlock>[]);

  /// The kind of the block.
  String type;

  /// The place where the text of the block begins.
  int start;

  /// The place where the text of the block ends.
  int end;

  /// The attributes of the block.
  Map<String, Object?> attributes;

  final List<DocumentBlock> _children;

  /// The blocks that stand inside the block.
  List<DocumentBlock> get children =>
      UnmodifiableListView<DocumentBlock>(_children);

  /// Puts the block inside the block.
  void addChild(DocumentBlock child) {
    _children.add(child);
  }

  /// Whether the block holds no text.
  bool get isEmpty => end <= start;

  @override
  String toString() => 'DocumentBlock($type, $start, $end)';
}
