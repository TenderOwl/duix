import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('The styles of the text of a field', () {
    test('the field holds a document with its text', () {
      final box = TextBox(text: 'The text of the field.');

      expect(box.document.text, 'The text of the field.');
      expect(box.buffer.text, 'The text of the field.');
      expect(box.document.ranges, isEmpty);
    });

    test('the chosen text becomes bold', () {
      final box = TextBox(text: 'The text of the field.');
      box.selection = const TextSelection(baseOffset: 0, extentOffset: 3);

      box.toggleBold();

      expect(box.isBoldActive, isTrue);
      expect(box.document.ranges.length, 1);
      final range = box.document.ranges.first;
      expect(range.tag, Document.strongTag);
      expect(range.start, 0);
      expect(range.end, 3);
    });

    test('the styles of the chosen text do not hide each other', () {
      final box = TextBox(text: 'The text of the field.');
      box.selection = const TextSelection(baseOffset: 0, extentOffset: 3);

      box.toggleBold();
      box.toggleItalic();
      box.toggleUnderline();
      box.toggleStrikethrough();

      expect(box.isBoldActive, isTrue);
      expect(box.isItalicActive, isTrue);
      expect(box.isUnderlineActive, isTrue);
      expect(box.isStrikethroughActive, isTrue);
      expect(box.document.ranges.length, 4);
    });

    test('the second call takes the style of the chosen text away', () {
      final box = TextBox(text: 'The text of the field.');
      box.selection = const TextSelection(baseOffset: 0, extentOffset: 3);

      box.toggleBold();
      box.toggleBold();

      expect(box.isBoldActive, isFalse);
      expect(box.document.ranges, isEmpty);
    });

    test('the style of the text follows the text', () {
      final box = TextBox(text: 'The text of the field.');
      box.selection = const TextSelection(baseOffset: 4, extentOffset: 8);
      box.toggleBold();

      box.moveCaret(0);
      box.insertText('A ');

      final range = box.document.ranges.first;
      expect(range.start, 6);
      expect(range.end, 10);
    });

    test('the change of the style is taken back with the text', () {
      final box = TextBox(text: 'The text of the field.');
      box.selection = const TextSelection(baseOffset: 0, extentOffset: 3);
      box.toggleBold();
      expect(box.isBoldActive, isTrue);

      box.undo();
      expect(box.isBoldActive, isFalse);
      expect(box.document.ranges, isEmpty);

      box.redo();
      expect(box.isBoldActive, isTrue);
    });

    test('the caret takes the style for the text that comes after it', () {
      final box = TextBox(text: 'The text of the field.');
      box.moveCaret(4);

      box.toggleBold();

      expect(box.isBoldActive, isTrue);
      expect(box.document.ranges.first.start, 4);
      expect(box.document.ranges.first.end, 4);
    });

    test('the keys of the styles change the chosen text', () {
      final box = TextBox(text: 'The text of the field.');
      final window = Window(content: box);
      box.focus();
      box.selection = const TextSelection(baseOffset: 0, extentOffset: 3);

      window.dispatchKeyDown('b', controlPressed: true);
      expect(box.isBoldActive, isTrue);
      window.dispatchKeyDown('i', controlPressed: true);
      expect(box.isItalicActive, isTrue);
      window.dispatchKeyDown('u', controlPressed: true);
      expect(box.isUnderlineActive, isTrue);
      window.dispatchKeyDown('x', controlPressed: true, shiftPressed: true);
      expect(box.isStrikethroughActive, isTrue);
    });

    test('the field tells the program about the change of the styles', () {
      final box = TextBox(text: 'The text of the field.');
      final changes = <String>[];
      box.addPropertyListener(
        (event) => changes.add(event.property.toString()),
      );
      box.selection = const TextSelection(baseOffset: 0, extentOffset: 3);

      box.toggleBold();

      expect(changes, contains(TextEditor.stylesProperty));
    });

    test('the styles of the text do not change the text of the file', () {
      final box = TextBox(text: 'The text of the field.');
      box.selection = const TextSelection(baseOffset: 0, extentOffset: 3);

      box.toggleBold();

      expect(box.text, 'The text of the field.');
      expect(box.document.text, 'The text of the field.');
    });
  });
}
