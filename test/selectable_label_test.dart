import 'dart:convert';
import 'dart:typed_data';

import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test('a click takes the focus and puts the caret into the text', () {
    final label = SelectableLabel(text: 'abcdef');
    final window = Window(width: 400, height: 100, content: label);

    window.dispatchPointerDown(_point(2));
    window.dispatchPointerUp(_point(2));

    expect(label.isFocused, isTrue);
    expect(label.selection, const TextSelection.collapsed(2));
    expect(label.hasPointerCapture, isFalse);
  });

  test('a drag chooses a part of the text', () {
    final label = SelectableLabel(text: 'abcdef');
    final window = Window(width: 400, height: 100, content: label);

    window.dispatchPointerDown(_point(1));
    expect(label.hasPointerCapture, isTrue);

    window.dispatchPointerMove(_point(4));

    expect(
      label.selection,
      const TextSelection(baseOffset: 1, extentOffset: 4),
    );
    expect(label.selectedText, 'bcd');

    window.dispatchPointerUp(_point(4));
    expect(label.hasPointerCapture, isFalse);
  });

  test('a drag backwards chooses the text between the two points', () {
    final label = SelectableLabel(text: 'abcdef');
    final window = Window(width: 400, height: 100, content: label);

    window.dispatchPointerDown(_point(4));
    window.dispatchPointerMove(_point(1));
    window.dispatchPointerUp(_point(1));

    expect(
      label.selection,
      const TextSelection(baseOffset: 4, extentOffset: 1),
    );
    expect(label.selectedText, 'bcd');
  });

  test('a click that does not drag takes the choice away', () {
    final label = SelectableLabel(text: 'abcdef')
      ..selection = const TextSelection(baseOffset: 1, extentOffset: 4);
    final window = Window(width: 400, height: 100, content: label);

    window.dispatchPointerDown(_point(2));
    window.dispatchPointerUp(_point(2));

    expect(label.selection, const TextSelection.collapsed(2));
    expect(label.selectedText, isEmpty);
  });

  test('the choice goes into the clipboard with the shortcut', () {
    final clipboard = _MemoryClipboard();
    final label = SelectableLabel(text: 'abcdef')
      ..selection = const TextSelection(baseOffset: 1, extentOffset: 4);
    final window = Window(width: 400, height: 100, content: label)
      ..clipboardHandler = clipboard;
    label.focus();

    window.dispatchKeyDown('c', controlPressed: true);

    expect(clipboard.readClipboardText(), 'bcd');
  });

  test('the whole text is chosen with the shortcut', () {
    final label = SelectableLabel(text: 'abcdef');
    final window = Window(width: 400, height: 100, content: label);
    label.focus();

    window.dispatchKeyDown('a', controlPressed: true);

    expect(
      label.selection,
      const TextSelection(baseOffset: 0, extentOffset: 6),
    );
    expect(label.selectedText, 'abcdef');
  });

  test('the listener hears about the change of the choice', () {
    var changes = 0;
    final label = SelectableLabel(
      text: 'abcdef',
      onSelectionChanged: () => changes++,
    );
    final window = Window(width: 400, height: 100, content: label);

    window.dispatchPointerDown(_point(1));
    window.dispatchPointerMove(_point(4));

    expect(changes, 2);

    label.clearSelection();
    expect(changes, 3);
  });

  test('the chosen text stands under the text', () {
    final label = SelectableLabel(text: 'abcdef')
      ..selection = const TextSelection(baseOffset: 1, extentOffset: 4);
    label.measure(const Size(400, 100));
    label.arrange(const Rect.fromLTWH(0, 0, 400, 100));

    final renderer = RecordingDrawingContext();
    label.render(renderer);

    final chosen = renderer.commands.whereType<DrawRectCommand>().where(
      (command) => command.paint.color == label.resolvedSelectionColor,
    );
    expect(chosen, isNotEmpty);
  });

  test('the text of the label takes the same room as the text of a label', () {
    final label = SelectableLabel(text: 'abcdef');
    final plain = Label(text: 'abcdef');

    label.measure(const Size(400, 100));
    plain.measure(const Size(400, 100));

    expect(label.desiredSize, plain.desiredSize);
  });

  test('the choice cannot stand outside of the text', () {
    final label = SelectableLabel(text: 'abcdef')
      ..selection = const TextSelection(baseOffset: 1, extentOffset: 4);

    label.text = 'ab';

    expect(
      label.selection,
      const TextSelection(baseOffset: 1, extentOffset: 2),
    );
  });

  test('the second button does not change the choice', () {
    final label = SelectableLabel(text: 'abcdef')
      ..selection = const TextSelection(baseOffset: 1, extentOffset: 4);
    final window = Window(width: 400, height: 100, content: label);

    window.dispatchPointerDown(_point(2), button: PointerButton.secondary);
    window.dispatchPointerUp(_point(2), button: PointerButton.secondary);

    expect(label.isFocused, isFalse);
    expect(
      label.selection,
      const TextSelection(baseOffset: 1, extentOffset: 4),
    );
  });

  test('the choice of the text is a part of the tree of the semantics', () {
    final label = SelectableLabel(text: 'abcdef');

    expect(label.semanticsRole, SemanticsRole.label);
    expect(label.semanticsName, 'abcdef');
  });
}

/// The point of the character of the text with the given offset.
///
/// The width of a character of the headless layout is 0.6 of the size of the
/// font, and the font of the label is 14 by default.
Point _point(double characterOffset) => Point(characterOffset * 8.4, 6);

/// A clipboard that keeps the text in the memory of the test.
final class _MemoryClipboard implements ClipboardHandler {
  final _formats = <String, Uint8List>{};

  @override
  String? readClipboardText() {
    final data = _formats[ClipboardMimeTypes.plainText];
    return data == null ? null : utf8.decode(data);
  }

  @override
  bool writeClipboardText(String text) {
    _formats
      ..clear()
      ..[ClipboardMimeTypes.plainText] = utf8.encode(text);
    return true;
  }

  @override
  bool hasClipboardData(String mimeType) => _formats.containsKey(mimeType);

  @override
  Uint8List? readClipboardData(String mimeType) {
    final data = _formats[mimeType];
    return data == null ? null : Uint8List.fromList(data);
  }

  @override
  bool writeClipboardData(Map<String, List<int>> formats) {
    _formats
      ..clear()
      ..addAll(
        formats.map(
          (mimeType, data) => MapEntry(mimeType, Uint8List.fromList(data)),
        ),
      );
    return true;
  }

  @override
  List<String> readClipboardMimeTypes() =>
      List<String>.unmodifiable(_formats.keys);

  @override
  bool clearClipboard() {
    _formats.clear();
    return true;
  }
}
