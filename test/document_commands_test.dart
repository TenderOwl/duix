import 'package:duix/dui.dart';
import 'package:test/test.dart';

Document _documentOf(String text) {
  final builder = DocumentBuilder();
  builder.openBlock(BlockTypes.paragraph);
  builder.write(text);
  builder.closeBlock();
  return builder.build();
}

void main() {
  group('the commands of the document', () {
    test('the bold command adds the tag and takes it away', () {
      final document = _documentOf('Hello world');
      document.buffer.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 5,
      );

      document.toggleTag(Document.strongTag);

      expect(document.styleAt(0).bold, isTrue);
      expect(document.styleAt(6).bold, isNull);
      expect(document.isTagActive(Document.strongTag), isTrue);

      document.toggleTag(Document.strongTag);

      expect(document.styleAt(0).bold, isNull);
      expect(document.isTagActive(Document.strongTag), isFalse);
    });

    test('the tag of the toolkit comes with its look', () {
      final document = _documentOf('Hello');
      document.buffer.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 5,
      );

      document.toggleTag(Document.strongTag);
      document.toggleTag(Document.emphasisTag);
      document.toggleTag(Document.codeTag);

      expect(document.tagTable.lookup(Document.strongTag)!.style.bold, isTrue);
      expect(
        document.tagTable.lookup(Document.emphasisTag)!.style.italic,
        isTrue,
      );
      expect(
        document.tagTable.lookup(Document.codeTag)!.style.fontFamily,
        'monospace',
      );
    });

    test('the caret takes the tag for the text that comes after it', () {
      final document = _documentOf('Hello');
      document.buffer.moveCaret(5);

      document.toggleTag(Document.strongTag);

      expect(document.isTagActive(Document.strongTag), isTrue);

      document.buffer.insertText('!');

      expect(document.text, 'Hello!');
      expect(document.styleAt(5).bold, isTrue);
    });

    test('the tag of the caret goes away when the command comes again', () {
      final document = _documentOf('Hello');
      document.buffer.moveCaret(5);

      document.toggleTag(Document.strongTag);
      document.toggleTag(Document.strongTag);

      document.buffer.insertText('!');

      expect(document.styleAt(5).bold, isNull);
    });

    test('the heading command changes the kind of the block', () {
      final document = _documentOf('Title');
      document.buffer.moveCaret(2);

      document.setHeadingLevel(2);

      expect(document.currentBlockType, BlockTypes.heading);
      expect(document.currentHeadingLevel, 2);
      expect(document.blocks.first.attributes['level'], 2);

      document.setHeadingLevel(0);

      expect(document.currentBlockType, BlockTypes.paragraph);
      expect(document.currentHeadingLevel, 0);
    });

    test('the quote command turns the block into a quote and back', () {
      final document = _documentOf('A speech');
      document.buffer.moveCaret(2);

      document.toggleQuote();

      expect(document.currentBlockType, BlockTypes.quote);

      document.toggleQuote();

      expect(document.currentBlockType, BlockTypes.paragraph);
    });

    test('the list command turns the block into an item of a list', () {
      final document = _documentOf('An item');
      document.buffer.moveCaret(2);

      document.toggleList();

      expect(document.currentBlockType, BlockTypes.listItem);
      expect(document.currentBlockAttributes['ordered'], isFalse);

      document.toggleList(ordered: true);

      expect(document.currentBlockType, BlockTypes.listItem);
      expect(document.currentBlockAttributes['ordered'], isTrue);

      document.toggleList(ordered: true);

      expect(document.currentBlockType, BlockTypes.paragraph);
    });

    test('the command of a block takes every block of the choice', () {
      final builder = DocumentBuilder();
      builder.openBlock(BlockTypes.paragraph);
      builder.write('one');
      builder.closeBlock();
      builder.openBlock(BlockTypes.paragraph);
      builder.write('two');
      builder.closeBlock();
      final document = builder.build();
      document.buffer.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 7,
      );

      document.setHeadingLevel(1);

      expect(document.blocks.first.type, BlockTypes.heading);
      expect(document.blocks.last.type, BlockTypes.heading);
    });

    test('the markup goes away from the chosen text', () {
      final document = _documentOf('Hello world');
      document.buffer.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 5,
      );
      document.toggleTag(Document.strongTag);
      document.applyStyle(TextStyle(color: const Color(0xFF0000FF)), 0, 5);

      document.removeMarkup();

      expect(document.styleAt(0).bold, isNull);
      expect(document.styleAt(0).color, isNull);
    });

    test('the undo takes the command of the markup back', () {
      final document = _documentOf('Hello world');
      document.buffer.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 5,
      );
      document.toggleTag(Document.strongTag);

      expect(document.undo(), isTrue);

      expect(document.styleAt(0).bold, isNull);

      expect(document.redo(), isTrue);

      expect(document.styleAt(0).bold, isTrue);
    });

    test('the undo takes the command of the block back', () {
      final document = _documentOf('Title');
      document.buffer.moveCaret(2);

      document.setHeadingLevel(1);

      expect(document.currentBlockType, BlockTypes.heading);

      document.undo();

      expect(document.currentBlockType, BlockTypes.paragraph);
    });
  });
}
