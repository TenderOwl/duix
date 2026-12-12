# The editor of a document with markup

The set has `TextBox`, `TextArea` and `RichText`: a field, a multiline field
and a text with parts of its own look. None of them is an editor of a
document. An editor of a document keeps the text of a document together with
its blocks, its markup, its objects and its bookmarks, and it lets a person
write, format and read all of it.

This page is the project of that editor: the model of the document, the file
format of the document, the way a program reads a foreign format into it and
writes it back, and the control that shows it. The project comes first, the
code follows it stage by stage.

## The shape of the model

The model is a flat text with tables of ranges over it. It is the shape of
Zed and of CodeMirror, and it is not the tree of TipTap.

```text
Document
├── buffer   TextBuffer      the text, the choice and the stack of the undo
├── tags     TextTagTable    the named styles of the document
├── marks    TextMarkTable   the named anchors of the document
├── blocks   DocumentBlock[] the structure: paragraphs, headings, lists
├── embeds   TextEmbed[]     the objects and the media inside the text
└── derived                  the syntax highlight and the found matches
```

The text is the spine of the document. Everything else is a range over it: a
block is a range, a piece of markup is a range, an object is a range, a
bookmark is a point. The choice and the caret are ranges too.

The reason is the toolkit itself. The text of the toolkit is already a flat
string with a choice and a stack of the undo (`TextBuffer`), the layout of the
text is already a paragraph of Skia with spans (the native ABI 15), and the
tags of the native layout are exactly the ranges of the document. A tree of
nodes would throw all of that away: every frame would flatten the tree back
into a string, the offsets of the choice would have to be counted through the
tree, and the stack of the undo would have to keep the shape of the tree
instead of the shape of the text.

A flat text has a price, and the price is paid in one place: when the text
changes, every range has to move with it. The rules of that move are written
down in this page, because every other part of the editor depends on them.

The blocks keep the structure, and the tags keep the inline markup. This split
is the same one that TipTap uses — a block and a mark are different kinds of
things — but the blocks here are ranges of the same text instead of nodes of a
tree.

## The layers of the model

The layers of the model are of two kinds, and the difference matters.

The stored layers are the ones that the file format keeps: the text, the
blocks, the ranges of the tags, the embeds and the marks. A program that
changes one of them changes the document, and the change goes to the stack of
the undo.

The derived layers are the ones that the document computes and throws away: the
highlight of the syntax, the matches of a search, the outline of the
headings. They never go to the file and never go to the stack of the undo, so
a program may compute them as often as it likes.

## `TextStyle`

`TextStyle` is the look of a piece of text. Every property of it may be left
out, and a property that is left out says nothing about the look: it is taken
from the text around, the way a span under another span in `RichText` takes
the look of the span that holds it.

```dart
final class TextStyle {
  TextStyle({
    bool? bold,
    bool? italic,
    bool? underline,
    bool? strikethrough,
    double? fontSize,
    String? fontFamily,
    Color? color,
    Color? backgroundColor,
    String? href,
    Map<String, Object?>? properties,
  });

  bool? get bold;
  bool? get italic;
  bool? get underline;
  bool? get strikethrough;
  double? get fontSize;
  String? get fontFamily;
  Color? get color;
  Color? get backgroundColor;
  String? get href;

  /// The look that comes from [other] on top of this one.
  TextStyle merge(TextStyle? other);
}
```

`merge` takes the properties of `other` that `other` has and keeps the rest.
The order of the merge is the order of the layers: the base look of the
document, then the tag of the block, then the ranges over the text.

The style keeps the properties it does not know in `properties`, so a file
with a property of its own does not lose it when the file is read and written
back.

## `TextTag` and `TextTagTable`

A tag is a named look. The table of the tags holds the names, and the
document holds the ranges where the tags apply.

```dart
final class TextTag {
  TextTag(this.name, this.style);
  final String name;
  final TextStyle style;
}

final class TextTagTable extends ObservableObject {
  TextTag? lookup(String name);
  bool contains(String name);
  void add(TextTag tag);
  bool remove(String name);
  Iterable<TextTag> get tags;
}
```

The named tags are the way a program names its styles: `strong`, `emphasis`,
`code`, `heading`. A file that keeps them by name keeps the meaning of the
document, and a program that reads the file can answer "is this text bold?"
without knowing how the theme paints a bold text.

## `TextMark` and `TextMarkTable`

A mark is a named anchor in the text. It is the bookmark of a document, the
place of a footnote and the target of a link inside the document.

```dart
final class TextMark {
  TextMark(this.name, this.offset, {this.leftGravity = true});
  final String name;
  int offset;
  final bool leftGravity;
}

final class TextMarkTable extends ObservableObject {
  TextMark? lookup(String name);
  TextMark? markAt(int offset);
  void add(TextMark mark);
  bool remove(String name);
  Iterable<TextMark> get marks;
}
```

The gravity of a mark says where it stands when the text is written at its
place. A mark with the gravity to the left stays before the text that comes
there, and a mark with the gravity to the right goes after it. The gravity to
the left is the usual one: a bookmark that stands before a word stays before
it when a letter is written in front of the word.

## `TextIter`

An iter is a place in the document. It is immutable, so it stays true while
the text changes, and a program may keep it and ask again later.

```dart
final class TextIter {
  const TextIter(this.document, this.offset);

  final Document document;
  final int offset;

  /// The character at the place, or an empty string at the end of the text.
  String get char;

  /// The text of the [count] characters that come after the place.
  String slice(int count);

  /// The block that holds the place.
  DocumentBlock? get block;

  /// The look of the text at the place.
  TextStyle get style;

  /// The tags that hold the place.
  List<TextTag> get tags;

  /// The marks that stand at the place.
  List<TextMark> get marks;

  bool get isAtStart;
  bool get isAtEnd;

  TextIter forward([int count = 1]);
  TextIter backward([int count = 1]);
  TextIter seek(int offset);
}
```

## The blocks

A block is a piece of the document with a kind: a paragraph, a heading, a
code block, a quote, an item of a list, a table.

```dart
final class DocumentBlock {
  DocumentBlock({
    required this.type,
    required this.start,
    required this.end,
    Map<String, Object?>? attributes,
    List<DocumentBlock>? children,
  });

  final String type;
  int start;
  int end;
  final Map<String, Object?> attributes;
  final List<DocumentBlock> children;
}
```

The kinds that the toolkit knows are named by the constants of `BlockTypes`:
`paragraph`, `heading`, `code`, `quote`, `listItem`, `table` and `divider`. A
program may use any other name: the kind of a block that the toolkit does not
know is kept as it is, and it is written back to the file unchanged.

The attributes of a block hold what the kind cannot say by itself:

| Kind | Attributes |
|---|---|
| `heading` | `level` — the level of the heading, from 1 to 6 |
| `listItem` | `ordered`, `depth` — the list of the item and its depth |
| `code` | `language` — the language of the code, for the highlight |
| `table` | `columns`, `rows` — the shape of the table |

The blocks of a document form a tree of two levels: a block holds the blocks
that are inside it, and a block that holds another block is a list item with
its items or a table with its cells. A program that reads a foreign format
writes this tree with `DocumentBuilder`.

## The embeds

An embed is an object inside the text: a picture, a video, a formula, a
widget of the program.

```dart
final class TextEmbed {
  TextEmbed({
    required this.id,
    required this.type,
    required this.start,
    required this.end,
    Map<String, Object?>? attributes,
  });

  final String id;
  final String type;
  int start;
  int end;
  final Map<String, Object?> attributes;
}
```

An embed takes a piece of the text: the range from `start` to `end` holds the
sign of the object (`\u{FFFC}`), and the layout puts the object in its place.
The sign keeps the length of the text and the length of the ranges true, so
the caret and the choice walk over an object as they walk over a letter.

The object takes a box of its own size in the text. The size comes from the
attributes of the object: `width` and `height` say how wide and how high the
box is, and the control falls back to `TextView.defaultEmbedWidth` and
`TextView.defaultEmbedHeight` when the attributes say nothing.

The layout of the text knows the places that hold an object.
`TextLayoutOptions` carries them as `TextLayoutPlaceholder`, and the layout
gives the boxes of the objects back with `placeholderRects()`. The native
backend puts a placeholder into the paragraph of Skia, so the sign of the
object is not drawn and the box of the object stands in its place. That is
the C ABI 16.

The type of an embed names the kind of the object: `image`, `video`, `audio`,
`widget`, `formula`. The program that shows the document answers the type
with a widget of its own, and the type that the toolkit does not know is kept
and written back as it is.

## `Document`

`Document` is the model of the whole document. It holds the text, the tables
and the lists, and it is the one that keeps them in step with each other.

```dart
final class Document extends ObservableObject {
  Document({
    TextBuffer? buffer,
    TextTagTable? tagTable,
    TextMarkTable? markTable,
    List<DocumentBlock>? blocks,
    List<TextStyleRange>? ranges,
    List<TextEmbed>? embeds,
  });

  final TextBuffer buffer;
  final TextTagTable tagTable;
  final TextMarkTable markTable;

  String get text;
  TextSelection get selection;
  int get caretOffset;

  List<DocumentBlock> get blocks;
  List<TextStyleRange> get ranges;
  List<TextEmbed> get embeds;

  // Reading.
  TextIter iterAt(int offset);
  TextStyle styleAt(int offset);
  List<TextTag> tagsAt(int offset);
  DocumentBlock? blockAt(int offset);
  TextEmbed? embedAt(int offset);
  List<TextMark> marksAt(int offset);

  // Writing.
  void applyTag(String name, int start, int end);
  void removeTag(String name, int start, int end);
  void applyStyle(TextStyle style, int start, int end);
  void insertEmbed(TextEmbed embed);
  void removeEmbed(String id);
  void insertBlock(DocumentBlock block);
  void removeBlock(DocumentBlock block);
  void setBlockType(
    DocumentBlock block,
    String type, {
    Map<String, Object?>? attributes,
  });

  bool get canUndo;
  bool get canRedo;
  bool undo();
  bool redo();
}
```

A range of a tag is a `TextStyleRange`:

```dart
final class TextStyleRange {
  TextStyleRange({
    required this.start,
    required this.end,
    this.tag,
    TextStyle? style,
  });

  int start;
  int end;
  final String? tag;
  final TextStyle style;
}
```

A range may name a tag or carry a look of its own, or both. When it names a
tag, the look of the tag comes first and the look of the range comes on top
of it. The ranges of a document are read in the order they are written in, so
the last range that holds a place wins.

The changes of the document go to the stack of the undo of the buffer, so one
`Ctrl+Z` takes back the last change of the text or the last change of the
markup, in the order they were made.

## How the ranges follow the text

The text of a document is changed by the person who writes it, by a paste and
by the undo. Every range of the document has to move with the text, and the
rules of that move are the same in all three cases.

Let the change replace the text from `start` to `end` with a text of `added`
characters. The text that was after `end` moves by `added - (end - start)`.

For a range from `a` to `b` and a change that replaces the text from
`start` to `end` with `added` characters:

| The change | The range |
|---|---|
| the text was written at `start`, and `start < a` | the range moves by `added` |
| the text was written at `start`, and `start == a` | the range grows: the new text joins it at the start |
| the text was written at `start`, and `a < start < b` | the range grows: the new text is inside it |
| the text was written at `start`, and `start == b` | the range stays: the new text is after it |
| the text was written at `start`, and `start > b` | the range stays |
| the text was replaced from `start` to `end`, and `b <= start` | the range stays |
| the text was replaced from `start` to `end`, and `a >= end` | the range moves by `added - (end - start)` |
| the range holds the text that went away | it keeps the text that came in the place of the text that went away |

The text that is written at the start of a range joins the range, and the
text that is written at the end of it does not. This is the rule of GTK: the
letters that come in front of a bold word are bold, and the letters that come
after it are not.

The blocks and the objects keep their own rule. A block takes the text that
is written at its start and at its end, so the paragraph grows with the
letters that come to it. An object takes no text at all: the letters that
come at its place push it away, and the object keeps its place in the text
of the document.

For a mark at the place `m`:

| The mark | Where it goes |
|---|---|
| `m < start` | it stays |
| `m > end` | it moves by `added - (end - start)` |
| `start <= m < end` | it goes to `start` |
| `m == start` and the text was written there | it stays with the gravity to the left, it moves with the gravity to the right |

The undo takes the change back, and the ranges walk the same way in the
other direction: the text that came is taken away and the text that went
comes back, so the ranges that moved forward move back. The change that was
taken back says the same thing as the change that was made: the text from
the start of the change to the end of it was replaced by the text that came.
The stack of the undo keeps the text and the markup in one order, so a change
of the markup that came after a change of the text is taken back first, and
the ranges are in the state they were in when the change of the text was
made.

The toolkit's `TextBuffer` tells about a change of the text with the place
of the change, the text that went away and the text that came:

```dart
enum TextChangeKind { applied, undone, redone }

final class TextBufferChange {
  const TextBufferChange({
    required this.start,
    required this.end,
    required this.removed,
    required this.inserted,
    required this.kind,
  });

  final int start;
  final int end;
  final String removed;
  final String inserted;
  final TextChangeKind kind;
}

void addChangeListener(TextBufferChangeListener listener);
void removeChangeListener(TextBufferChangeListener listener);
```

This is the only change in the buffer that the editor needs, and every other
program may use it as well: a program that watches the text of a field may
now hear where the text changed, and not only that it changed.

## The file of the document

The file of a document is JSON. It keeps the text, the blocks, the ranges,
the embeds and the marks, and it keeps the parts it does not know.

```json
{
  "format": "duix.document",
  "version": 1,
  "text": "Hello world\nSecond line",
  "tags": {
    "strong": {"bold": true},
    "code": {"fontFamily": "monospace", "backgroundColor": "#EEEEEE"}
  },
  "ranges": [
    {"tag": "strong", "start": 0, "end": 5},
    {"style": {"italic": true}, "start": 6, "end": 11}
  ],
  "blocks": [
    {"type": "heading", "start": 0, "end": 11, "attributes": {"level": 1}},
    {"type": "paragraph", "start": 12, "end": 23}
  ],
  "embeds": [
    {"id": "picture-1", "type": "image", "start": 24, "end": 25,
     "attributes": {"src": "picture.png", "width": 320}}
  ],
  "marks": [
    {"name": "beginning", "offset": 0, "leftGravity": true}
  ],
  "attributes": {}
}
```

The parts of the file:

| Part | What it holds |
|---|---|
| `format` | the name of the format, `duix.document` |
| `version` | the version of the format, `1` |
| `text` | the whole text of the document |
| `tags` | the named looks: a name and a look |
| `ranges` | the pieces of the text that have a look of their own |
| `blocks` | the structure of the document |
| `embeds` | the objects inside the text |
| `marks` | the named anchors |
| `attributes` | the parts of the document itself that the toolkit does not know |

The ranges are given in the order they are read in, and the last range that
holds a place wins. The blocks and the ranges are given by their places in
the text, counted in the code units of UTF-16, the same way the choice of
the buffer is counted.

The color of a look is a string: `#RRGGBB` or `#AARRGGBB`.

The file keeps what it does not know. A block of a kind that the toolkit does
not know is kept with its kind and its attributes, an attribute that the
toolkit does not know stays in the `attributes` of the block, the embed or the
document, and a property of a look that the toolkit does not know stays in
the `properties` of the look. A file that goes through the toolkit and comes
back holds the same parts it held before, apart from the order of the ranges
and the spaces of the text.

## The import and the export

A program that reads a foreign format and writes it back answers two
questions: can it read these bytes, and what is the document in them. The
format that the toolkit knows is one such program.

```dart
abstract class DocumentImporter {
  /// The name of the format, for the menu of the program.
  String get format;

  /// Whether the bytes are of this format.
  bool canRead(List<int> bytes);

  /// The document of the bytes.
  Document read(List<int> bytes);
}

abstract class DocumentExporter {
  /// The name of the format, for the menu of the program.
  String get format;

  /// The bytes of the document.
  List<int> write(Document document);
}
```

A format that reads and writes is both, and the toolkit gives it a base:

```dart
abstract class DocumentCodec implements DocumentImporter, DocumentExporter {}
```

The format of the toolkit itself is `DocumentFormat`:

```dart
final class DocumentFormat extends DocumentCodec {
  DocumentFormat({this.format = 'duix.document', this.version = 1});

  final String format;
  final int version;

  @override
  bool canRead(List<int> bytes);

  @override
  Document read(List<int> bytes);

  @override
  List<int> write(Document document);
}
```

A program that writes its own format makes one class, and the class answers
`canRead`, `read` and `write`.

The formats that the toolkit knows are here: `DocumentFormat` for the file of
the toolkit, `MarkdownCodec` for Markdown, `HtmlCodec` for HTML and
`DocxCodec` for the file of Word. A format that reads and writes is both, so
a program may offer the formats it knows and let the person choose one.

The file of a document of Word is a package: a ZIP archive with the parts of
the document inside it. `DocxCodec` reads the paragraphs, the headings, the
lists, the quotes, the pieces of code, the bold, the slanted, the underlined,
the struck through, the color of the text, the links and the pictures, and it
writes them back. The archive is read and written by `ZipReader` and
`ZipWriter`, and the parts of it are XML, which is read and written by
`parseXml` and `XmlWriter`. The squeeze of the archive needs `dart:io`,
because the squeeze of the archives is a part of the library of the system.

The picture of an object of the document keeps its bytes in the attribute
`data` of the object, written as a string of the alphabet of the base of 64.
A picture without its bytes cannot be written into the file of Word, so the
object is left out of it.

## `DocumentBuilder`

The builder is the way a program writes a document without counting the
places of the text by hand. A program that reads Markdown or HTML walks the
source and calls the builder, and the builder keeps the text, the blocks and
the tags of the document in step.

```dart
final class DocumentBuilder {
  DocumentBuilder({Document? document});

  /// Writes the text with the look that is open now.
  void write(String text);

  /// Opens a block. The blocks nest.
  void openBlock(String type, {Map<String, Object?>? attributes});

  /// Closes the block that is open.
  void closeBlock();

  /// Opens a tag with its look.
  void pushTag(String name, TextStyle style);

  /// Closes the tag that is open.
  void popTag();

  /// Puts an object into the text.
  void insertEmbed({
    required String type,
    Map<String, Object?>? attributes,
    String? id,
  });

  /// The document that was written.
  Document build();
}
```

A reader of Markdown looks like this:

```dart
final class MarkdownImporter extends DocumentCodec {
  @override
  String get format => 'markdown';

  @override
  bool canRead(List<int> bytes) => ...;

  @override
  Document read(List<int> bytes) {
    final builder = DocumentBuilder();
    // ... walk the lines of the source ...
    builder.openBlock('heading', attributes: {'level': 1});
    builder.write('Title');
    builder.closeBlock();
    return builder.build();
  }
}
```

The builder holds the tags that are open, so a reader of Markdown writes
`**bold**` as a tag that is opened and closed around the text, and the
builder keeps the range of the tag with its place in the text.

## `TextView`

`TextView` is the control that shows the document and lets a person write it.
It takes the same place in the set of the toolkit that `TextView` takes in
GTK: `TextBox` and `TextArea` are for a line and for a plain text, and
`TextView` is for a document.

```dart
final class TextView extends TemplatedControl {
  TextView({
    Document? document,
    double fontSize = 14,
    String? fontFamily,
    Color? color,
    Color? background,
    Color? selectionColor,
    Color? caretColor,
    bool readOnly = false,
  });

  Document get document;
  set document(Document value);

  double get fontSize;
  String? get fontFamily;
  bool get readOnly;

  TextSelection get selection;
  int get caretOffset;

  // The commands of the writing.
  void toggleBold();
  void toggleItalic();
  void toggleUnderline();
  void toggleStrikethrough();
  void toggleCode();

  void setHeadingLevel(int level);
  void toggleQuote();
  void toggleBulletList();
  void toggleOrderedList();

  void removeMarkup();

  // The commands of the clipboard.
  bool copySelection();
  bool cutSelection();
  bool paste();

  // The objects of the document.
  String insertEmbed({
    required String type,
    double? width,
    double? height,
    Map<String, Object?>? attributes,
  });
  bool removeEmbed(String id);
  TextEmbed? get selectedEmbed;
  Rect? embedRect(String id);

  TextEmbedBuilder? get embedBuilder;
  TextEmbedPainter? get embedPainter;

  // The state of the commands, for the panel of the program.
  bool get isBold;
  bool get isItalic;
  bool get isUnderlined;
  bool get isStrikethrough;
  bool get isCode;
  bool get isQuote;
  bool get isBulletList;
  bool get isOrderedList;
  int get headingLevel;

  bool undo();
  bool redo();
}
```

The commands of the writing are the commands of the document itself:
`toggleTag`, `setHeadingLevel`, `toggleQuote`, `toggleList` and
`removeMarkup` change the markup of the document, and the undo of the document
takes the change back. The keys of the control do the same: `Ctrl+B` is bold,
`Ctrl+I` is slanted, `Ctrl+U` is underlined, `Ctrl+E` is monospaced,
`Ctrl+Shift+X` is struck through, `Ctrl+Alt+1` to `Ctrl+Alt+6` are the
headings, `Ctrl+Shift+7` is the numbered list and `Ctrl+Shift+8` is the list of
dots.

The control shows the blocks one under another, and it lays the text out line
by line: every line of a block is a layout of the text of its own, and the look
of its parts comes from the ranges of the document — the ranges that fall inside
the line become the spans of the layout, the same way the spans of `RichText`
do. The attributes of the block give its margin, its indent and its background,
and a block of the kind `code` is drawn with the font of the code.

The control lays out the lines that are seen only. A line outside the window
takes the estimated height: the mean height of the lines of the same look (the
size and the family of the font) that were laid out, and the height that the
block gives when no line of that look was laid out yet. The estimate is learned
once and stays, so the text above the window does not move while a person
scrolls, and it is forgotten when the width, the font or the zoom changes. The
first line that is seen keeps its place when the heights become exact, and the
layouts of the lines that the window left are released, so a document that is
scrolled from the start to the end does not keep the layouts of all its lines.
A document of 50 000 lines opens in a moment, and a change of the zoom lays the
visible lines out again instead of the whole text.

The control follows the caret: when the caret moves out of the window, the text
scrolls to it, until the person scrolls the text himself.

The control takes the text that the keyboard gives it, and the composition of
an input method (IME) is not supported yet.

The choice and the caret are the choice and the caret of the buffer of the
document, and the keys of the editing work as they work in `TextBox`.

The objects of the document stand in the text as boxes. The program says what
an object looks like in two ways: `embedPainter` draws the object in the box
that the object takes, and `embedBuilder` gives the object a widget of the
program. The widget is made when the object shows up and it stays with the
control until the object is gone, and it takes the pointer, so a program hears
the click on its own object before the control hears it.

## The highlight of the syntax

The highlight of the syntax is a derived layer: it is computed from the text
and it is never kept.

```dart
abstract class SyntaxHighlighter {
  /// The name of the language, as the attribute of a code block holds it.
  String get language;

  /// The look of the parts of the text.
  List<TextStyleRange> highlight(String text);
}

final class SyntaxRegistry {
  void register(SyntaxHighlighter highlighter);
  bool unregister(String language);
  SyntaxHighlighter? lookup(String language);
  List<String> get languages;
}
```

The control asks the registry for the highlighter of the language of the
block and lays the text of the block out with the ranges of the highlighter
on top of the ranges of the document. The program of the document registers
its highlighter, and the document itself does not know that the syntax is
highlighted.

The ranges of the highlighter may lie on top of each other and on top of the
ranges of the document, so the control resolves them before the text is laid
out: the look of every piece of the text is put together, and the pieces that
have a look of their own become the spans of the layout. The spans never lie
on top of each other, because the layout of the text takes them in order.

The order of the looks is the same as the order of the document: the
highlight of the syntax is the base, the look of the tags comes on top of it,
and the look that the ranges carry by themselves comes on top of that. So the
markup of a person lies on top of the highlight of the syntax, and the
highlight never hides what the person wrote.

The same shape serves the search: the matches of a search are ranges that are
computed and thrown away, and the control may draw them over the text.

## The stages of the work

| Stage | What it brings |
|---|---|
| 67 | the project of this page: the model, the format, the import, the export and the control |
| 68 | the model: `Document`, `TextStyle`, the tags, the marks, the iter, the blocks, the embeds and the rules that move the ranges with the text |
| 69 | the format of the file, the builder and the import and the export of Markdown and of HTML |
| 70 | the control: the blocks, the look of the parts, the choice, the caret and the scroll |
| 71 | the writing: the commands of the markup, the blocks of the writing and the undo of the markup |
| 72 | the objects and the media: the objects of the text, the widgets of the program and the sign of the object in the native layout |
| 73 | the highlight of the syntax: the highlighter, the registry and the layer that is derived |
| 74 | the format of Word: the import and the export of `docx` |

The stage 72 asks the native layer for the sign of an object in the text, so
the native ABI grows to 16 and the libraries of every platform are built
again.
