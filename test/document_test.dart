import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test('the document holds the text and the paragraph over it', () {
    final document = Document(buffer: TextBuffer(text: 'Hello'));

    expect(document.text, 'Hello');
    expect(document.blocks.length, 1);
    expect(document.blocks.first.type, BlockTypes.paragraph);
    expect(document.blocks.first.start, 0);
    expect(document.blocks.first.end, 5);
  });

  test('the range of the text moves with the text that came before it', () {
    final document = Document(buffer: TextBuffer(text: 'Hello world'));
    document.applyStyle(TextStyle(bold: true), 6, 11);

    document.buffer.replaceRange(0, 0, '> ');

    expect(document.text, '> Hello world');
    expect(document.ranges.first.start, 8);
    expect(document.ranges.first.end, 13);
  });

  test('the text that is written at the end of a range stays outside it', () {
    final document = Document(buffer: TextBuffer(text: 'Hello world'));
    document.applyStyle(TextStyle(bold: true), 6, 11);

    document.buffer.replaceRange(11, 11, '!');

    expect(document.ranges.first.start, 6);
    expect(document.ranges.first.end, 11);
    expect(document.styleAt(11).bold, isNull);
  });

  test('the text that is written at the start of a range joins it', () {
    final document = Document(buffer: TextBuffer(text: 'Hello world'));
    document.applyStyle(TextStyle(bold: true), 6, 11);

    document.buffer.replaceRange(6, 6, '>');

    expect(document.ranges.first.start, 6);
    expect(document.ranges.first.end, 12);
    expect(document.styleAt(6).bold, isTrue);
  });

  test('the range that holds the text that went away keeps what came', () {
    final document = Document(buffer: TextBuffer(text: 'Hello world'));
    document.applyStyle(TextStyle(bold: true), 0, 11);

    document.buffer.replaceRange(6, 11, 'x');

    expect(document.text, 'Hello x');
    expect(document.ranges.first.start, 0);
    expect(document.ranges.first.end, 7);
  });

  test('the undo takes the range back with the text', () {
    final document = Document(buffer: TextBuffer(text: 'Hello world'));
    document.applyStyle(TextStyle(bold: true), 6, 11);
    document.buffer.replaceRange(0, 0, '> ');

    expect(document.undo(), isTrue);

    expect(document.text, 'Hello world');
    expect(document.ranges.first.start, 6);
    expect(document.ranges.first.end, 11);
  });

  test('the undo takes the change of the markup back', () {
    final document = Document(buffer: TextBuffer(text: 'Hello world'));
    document.applyStyle(TextStyle(bold: true), 6, 11);

    expect(document.ranges.length, 1);
    expect(document.undo(), isTrue);

    expect(document.ranges.length, 0);
    expect(document.styleAt(6).bold, isNull);
  });

  test('the redo returns the change of the markup', () {
    final document = Document(buffer: TextBuffer(text: 'Hello world'));
    document.applyStyle(TextStyle(bold: true), 6, 11);
    document.undo();

    expect(document.redo(), isTrue);

    expect(document.ranges.length, 1);
    expect(document.styleAt(6).bold, isTrue);
  });

  test('the look of the text is the look of the tag', () {
    final document = Document(buffer: TextBuffer(text: 'Hello world'));
    document.tagTable.add(TextTag('strong', TextStyle(bold: true)));

    document.applyTag('strong', 0, 5);

    expect(document.styleAt(0).bold, isTrue);
    expect(document.styleAt(6).bold, isNull);
    expect(document.tagsAt(0).single.name, 'strong');
    expect(document.tagsAt(6), isEmpty);
  });

  test('the look of the range comes on top of the look of the tag', () {
    final document = Document(buffer: TextBuffer(text: 'Hello world'));
    document.tagTable.add(TextTag('strong', TextStyle(bold: true)));
    document.applyTag('strong', 0, 5);

    document.applyStyle(TextStyle(bold: false), 0, 5);

    expect(document.styleAt(0).bold, isFalse);
    expect(document.tagsAt(0).single.name, 'strong');
  });

  test('the tag is made when the table does not hold it', () {
    final document = Document(buffer: TextBuffer(text: 'Hello'));

    document.applyTag('emphasis', 0, 5);

    expect(document.tagTable.contains('emphasis'), isTrue);
    expect(document.tagsAt(0).single.name, 'emphasis');
  });

  test('the block of the place is the block that holds it', () {
    final document = Document(
      buffer: TextBuffer(text: 'Hello\nworld'),
      blocks: [
        DocumentBlock(type: BlockTypes.heading, start: 0, end: 5),
        DocumentBlock(type: BlockTypes.paragraph, start: 6, end: 11),
      ],
    );

    expect(document.blockAt(3)!.type, BlockTypes.heading);
    expect(document.blockAt(8)!.type, BlockTypes.paragraph);
    expect(document.blockAt(8)!.start, 6);
  });

  test('the block grows with the text that is written at its end', () {
    final document = Document(buffer: TextBuffer(text: 'Hello'));

    document.buffer.replaceRange(5, 5, '!');

    expect(document.blocks.first.end, 6);
  });

  test('the object stands in the place of its sign', () {
    final document = Document(
      buffer: TextBuffer(text: 'Hello ${TextEmbed.objectCharacter} world'),
    );
    document.insertEmbed(TextEmbed(id: 'a', type: 'image', start: 6, end: 7));

    expect(document.embedAt(6)!.id, 'a');
    expect(document.embedAt(8), isNull);

    document.buffer.replaceRange(0, 0, '> ');

    expect(document.embedAt(8)!.id, 'a');
  });

  test('the marks move with the text', () {
    final document = Document(buffer: TextBuffer(text: 'Hello world'));
    document.markTable.add(TextMark('begin', 6));

    document.buffer.replaceRange(0, 0, '> ');

    expect(document.markTable.lookup('begin')!.offset, 8);
    expect(document.marksAt(8).single.name, 'begin');
  });

  test('the mark keeps the gravity that it was given', () {
    final document = Document(buffer: TextBuffer(text: 'Hello world'));
    document.markTable.add(TextMark('left', 6));
    document.markTable.add(TextMark('right', 6, leftGravity: false));

    document.buffer.replaceRange(6, 6, '> ');

    expect(document.markTable.lookup('left')!.offset, 6);
    expect(document.markTable.lookup('right')!.offset, 8);
  });

  test('the place in the document tells the character and the text', () {
    final document = Document(buffer: TextBuffer(text: 'Hello world'));
    document.applyStyle(TextStyle(bold: true), 6, 11);

    final iter = document.iterAt(7);

    expect(iter.char, 'o');
    expect(iter.slice(3), 'orl');
    expect(iter.style.bold, isTrue);
    expect(iter.block, isNotNull);
  });

  test('the place in the document steps over the pair of a surrogate', () {
    final document = Document(buffer: TextBuffer(text: 'a\u{1F600}b'));

    expect(document.iterAt(1).forward().offset, 3);
    expect(document.iterAt(3).backward().offset, 1);
    expect(document.iterAt(1).seek(99).offset, 4);
  });

  test('the look keeps the properties it does not know', () {
    final style = TextStyle(properties: <String, Object?>{'weight': 700});

    expect(style.properties['weight'], 700);

    final merged = style.merge(TextStyle(bold: true));

    expect(merged.bold, isTrue);
    expect(merged.properties['weight'], 700);
    expect(style.bold, isNull);
  });

  test('the table of the tags holds the names and tells that it changed', () {
    final table = TextTagTable();
    var changes = 0;
    table.addPropertyListener((event) => changes++);

    table.add(TextTag('strong', TextStyle(bold: true)));

    expect(table.contains('strong'), isTrue);
    expect(table.lookup('strong')!.style.bold, isTrue);
    expect(table.length, 1);
    expect(changes, 1);

    expect(table.remove('strong'), isTrue);
    expect(table.length, 0);
    expect(changes, 2);
  });

  test('the buffer tells where the text changed', () {
    final buffer = TextBuffer(text: 'Hello');
    final changes = <TextBufferChange>[];
    buffer.addChangeListener(changes.add);

    buffer.replaceRange(0, 0, '> ');

    expect(changes.length, 1);
    expect(changes.first.start, 0);
    expect(changes.first.end, 0);
    expect(changes.first.inserted, '> ');
    expect(changes.first.kind, TextChangeKind.applied);

    buffer.undo();

    expect(changes.last.kind, TextChangeKind.undone);
    expect(changes.last.removed, '> ');

    buffer.redo();

    expect(changes.last.kind, TextChangeKind.redone);
  });
}
