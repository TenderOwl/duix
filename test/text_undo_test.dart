import 'dart:typed_data';

import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('The undo of the text', () {
    test('the change of the text can be taken back and returned', () {
      final buffer = TextBuffer(text: 'abc')..moveCaret(3);
      buffer.insertText('d');

      expect(buffer.text, 'abcd');
      expect(buffer.canUndo, isTrue);
      expect(buffer.canRedo, isFalse);

      expect(buffer.undo(), isTrue);
      expect(buffer.text, 'abc');
      expect(buffer.canUndo, isFalse);
      expect(buffer.canRedo, isTrue);

      expect(buffer.redo(), isTrue);
      expect(buffer.text, 'abcd');
      expect(buffer.canUndo, isTrue);
      expect(buffer.canRedo, isFalse);
    });

    test('the undo brings the caret back', () {
      final buffer = TextBuffer(text: 'abc')..moveCaret(3);
      buffer.insertText('d');
      expect(buffer.caretOffset, 4);

      buffer.undo();
      expect(buffer.caretOffset, 3);
    });

    test('the letters that come one after another are one step', () {
      final buffer = TextBuffer();
      buffer.insertText('a');
      buffer.insertText('b');
      buffer.insertText('c');

      expect(buffer.undoStack.undoCount, 1);
      buffer.undo();
      expect(buffer.text, isEmpty);

      buffer.redo();
      expect(buffer.text, 'abc');
    });

    test('the letters that the backspace key takes away are one step', () {
      final buffer = TextBuffer(text: 'abc');
      buffer.deleteBackward();
      buffer.deleteBackward();

      expect(buffer.undoStack.undoCount, 1);
      expect(buffer.text, 'a');

      buffer.undo();
      expect(buffer.text, 'abc');
      expect(buffer.caretOffset, 3);
    });

    test('the move of the caret ends the run of the letters', () {
      final buffer = TextBuffer(text: 'ab');
      buffer.insertText('c');
      buffer.moveCaret(0);
      buffer.insertText('x');

      expect(buffer.undoStack.undoCount, 2);
      buffer.undo();
      expect(buffer.text, 'abc');
      buffer.undo();
      expect(buffer.text, 'ab');
    });

    test('the change of the selection can be taken back', () {
      final buffer = TextBuffer(text: 'abcdef')
        ..selection = const TextSelection(baseOffset: 1, extentOffset: 4);
      buffer.insertText('X');

      expect(buffer.text, 'aXef');
      buffer.undo();
      expect(buffer.text, 'abcdef');
      expect(
        buffer.selection,
        const TextSelection(baseOffset: 1, extentOffset: 4),
      );
    });

    test('the text that the program set can be taken back', () {
      final buffer = TextBuffer(text: 'abc');
      buffer.text = 'xyz';

      expect(buffer.text, 'xyz');
      buffer.undo();
      expect(buffer.text, 'abc');
      expect(buffer.caretOffset, 3);

      buffer.redo();
      expect(buffer.text, 'xyz');
    });

    test('a new change throws the changes that could be returned away', () {
      final buffer = TextBuffer(text: 'abc');
      buffer.insertText('d');
      buffer.undo();
      expect(buffer.canRedo, isTrue);

      buffer.insertText('e');
      expect(buffer.canRedo, isFalse);
      expect(buffer.text, 'abce');
    });

    test('the stack keeps the limit of the changes', () {
      final buffer = TextBuffer(text: '', undoStack: UndoStack(limit: 3));
      buffer.text = 'a';
      buffer.text = 'ab';
      buffer.text = 'abc';
      buffer.text = 'abcd';

      expect(buffer.undoStack.undoCount, 3);
      buffer.undo();
      buffer.undo();
      buffer.undo();
      expect(buffer.text, 'a');
      expect(buffer.canUndo, isFalse);
    });

    test('the text from outside is a step of its own', () {
      final buffer = TextBuffer();
      buffer.insertText('ab');
      buffer.replaceSelection('c', mergeable: false);

      expect(buffer.undoStack.undoCount, 2);
      buffer.undo();
      expect(buffer.text, 'ab');
      buffer.undo();
      expect(buffer.text, isEmpty);
    });

    test('the empty stack keeps quiet', () {
      final buffer = TextBuffer(text: 'abc');

      expect(buffer.canUndo, isFalse);
      expect(buffer.undo(), isFalse);
      expect(buffer.redo(), isFalse);
      expect(buffer.text, 'abc');
    });
  });

  group('The undo of the field of text', () {
    test('Ctrl+Z takes the change back and Ctrl+Shift+Z returns it', () {
      final box = TextBox(text: 'abc');
      final window = Window(content: box);
      box.focus();

      window.dispatchTextInput('d');
      expect(box.text, 'abcd');

      window.dispatchKeyDown('z', controlPressed: true);
      expect(box.text, 'abc');

      window.dispatchKeyDown('z', controlPressed: true, shiftPressed: true);
      expect(box.text, 'abcd');
    });

    test('the field knows whether it can undo and redo', () {
      final box = TextBox(text: 'abc');
      final window = Window(content: box);
      box.focus();

      expect(box.canUndo, isFalse);
      expect(box.canRedo, isFalse);

      window.dispatchTextInput('d');
      expect(box.canUndo, isTrue);

      box.undo();
      expect(box.canUndo, isFalse);
      expect(box.canRedo, isTrue);

      box.redo();
      expect(box.canUndo, isTrue);
      expect(box.canRedo, isFalse);
    });

    test('the field and its buffer share one stack', () {
      final box = TextBox(text: 'abc');

      expect(box.undoStack, same(box.buffer.undoStack));
    });

    test('the undo keeps the two-way binding in step', () {
      final source = ObservableValue<String>('abc');
      final box = TextBox()
        ..bind(
          TextBox.textProperty,
          source.asBinding(),
          mode: BindingMode.twoWay,
        );
      final window = Window(content: box);
      box.focus();

      // The text came from the binding, so the caret stands where it was.
      box.moveCaret(3);
      window.dispatchTextInput('d');
      expect(source.value, 'abcd');

      box.undo();
      expect(source.value, 'abc');
      expect(box.text, 'abc');
    });

    test('the paste of the field is a step of its own', () {
      final clipboard = _FakeClipboard();
      final box = TextBox(text: 'ab');
      final window = Window(content: box)..clipboardHandler = clipboard;
      box.focus();

      window.dispatchTextInput('c');
      clipboard.text = 'X';
      window.dispatchKeyDown('v', controlPressed: true);
      expect(box.text, 'abcX');

      box.undo();
      expect(box.text, 'abc');
      box.undo();
      expect(box.text, 'ab');
    });

    test('the letters that come one after another are one step', () {
      final box = TextBox();
      final window = Window(content: box);
      box.focus();

      window.dispatchTextInput('a');
      window.dispatchTextInput('b');
      window.dispatchTextInput('c');

      expect(box.undoStack.undoCount, 1);
      window.dispatchKeyDown('z', controlPressed: true);
      expect(box.text, isEmpty);
    });

    test('the undo of the field does nothing without a change', () {
      final box = TextBox(text: 'abc');
      final window = Window(content: box);
      box.focus();

      window.dispatchKeyDown('z', controlPressed: true);
      window.dispatchKeyDown('z', controlPressed: true, shiftPressed: true);
      expect(box.text, 'abc');
    });
  });
}

final class _FakeClipboard implements ClipboardHandler {
  String? text;

  @override
  String? readClipboardText() => text;

  @override
  bool writeClipboardText(String text) {
    this.text = text;
    return true;
  }

  @override
  bool hasClipboardData(String mimeType) => false;

  @override
  Uint8List? readClipboardData(String mimeType) => null;

  @override
  bool writeClipboardData(Map<String, List<int>> formats) => false;

  @override
  List<String> readClipboardMimeTypes() => const <String>[];

  @override
  bool clearClipboard() => false;
}
