import 'dart:convert';
import 'dart:typed_data';

import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test('the field shows the mask instead of the text', () async {
    final box = PasswordBox(text: 'secret');
    final window = Window(width: 400, height: 100, content: box);
    await window.show();
    window.updateLayout();

    final drawn = _drawnText(box);

    expect(drawn, isNotEmpty);
    expect(drawn.join(), '••••••');
  });

  test('the text of the field stays in the control', () {
    final box = PasswordBox(text: 'secret');

    expect(box.text, 'secret');
  });

  test('the mask can be changed', () async {
    final box = PasswordBox(text: 'secret');
    final window = Window(width: 400, height: 100, content: box);
    await window.show();
    window.updateLayout();

    box.mask = '*';
    window.updateLayout();

    expect(_drawnText(box).join(), '******');

    // A field without a mask shows its text as it is.
    box.mask = null;
    window.updateLayout();

    expect(_drawnText(box).join(), 'secret');
  });

  test('the mask stands where the characters stand', () {
    final box = PasswordBox(text: 'abcdef');
    final plain = TextBox(text: 'abcdef');

    final masked = box.layoutForRender(box.displayText);
    final shown = plain.layoutForRender('abcdef');

    // The mask has a character for every character of the text, so the caret
    // and the choice keep their places.
    expect(masked.caretRect(3).left, shown.caretRect(3).left);
    expect(
      masked.selectionRects(1, 4).length,
      shown.selectionRects(1, 4).length,
    );
  });

  test('the semantics does not tell the text', () {
    final box = PasswordBox(text: 'secret');

    expect(box.semanticsValue, '••••••');
    expect(box.semanticsValue, isNot(contains('secret')));
  });

  test('the choice of the text works like in any other field', () {
    final clipboard = _MemoryClipboard();
    final box = PasswordBox(text: 'abcdef');
    final window = Window(width: 400, height: 100, content: box)
      ..clipboardHandler = clipboard;

    window.dispatchPointerDown(_point(1));
    window.dispatchPointerMove(_point(4));
    window.dispatchPointerUp(_point(4));

    expect(box.selection, const TextSelection(baseOffset: 1, extentOffset: 4));
    expect(box.selectedText, 'bcd');

    window.dispatchKeyDown('c', controlPressed: true);
    expect(clipboard.readClipboardText(), 'bcd');
  });

  test('the field of a password is a field of the text', () {
    final box = PasswordBox(text: 'secret');

    expect(box, isA<TextBox>());
    expect(box.semanticsRole, SemanticsRole.textBox);
    expect(box.mask, PasswordBox.defaultMask);
  });
}

/// The texts that the field has drawn.
List<String> _drawnText(UIElement element) {
  final renderer = RecordingDrawingContext();
  element.render(renderer);
  return renderer.commands
      .whereType<DrawTextCommand>()
      .map((command) => command.text)
      .toList();
}

/// The point of the character of the text with the given offset.
///
/// The width of a character of the headless layout is 0.6 of the size of the
/// font, and the font of the field is 14 by default.
Point _point(double characterOffset) => Point(8 + characterOffset * 8.4, 12);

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
