import 'package:duix/dui.dart';
import 'package:test/test.dart';

Document _documentOf(List<String> texts, {String type = BlockTypes.paragraph}) {
  final builder = DocumentBuilder();
  for (final text in texts) {
    builder.openBlock(type);
    builder.write(text);
    builder.closeBlock();
  }
  return builder.build();
}

final class _RecordingTextInputHandler implements TextInputHandler {
  final List<Rect> areas = <Rect>[];
  final List<double> cursors = <double>[];

  @override
  void startTextInput(Window window) {}

  @override
  void stopTextInput(Window window) {}

  @override
  void setTextInputArea(Window window, Rect area, double cursorX) {
    areas.add(area);
    cursors.add(cursorX);
  }
}

void main() {
  group('TextView IME composition', () {
    test('the composed text shows without changing the document', () async {
      final view = TextView(document: _documentOf(['one two']), fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      view.focus();
      view.document.buffer.moveCaret(3);
      await window.show();

      window.dispatchTextEditing(
        'かな',
        compositionStart: 1,
        compositionLength: 1,
      );

      expect(view.hasComposition, isTrue);
      expect(view.compositionText, 'かな');
      expect(
        view.compositionSelection,
        const TextSelection(baseOffset: 1, extentOffset: 2),
      );
      expect(view.document.text, 'one two');

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);
      expect(
        renderer.commands.whereType<DrawTextCommand>().map((e) => e.text),
        contains('oneかな two'),
      );
    });

    test(
      'the composed text replaces the choice while it is composed',
      () async {
        final view = TextView(document: _documentOf(['abcdef']), fontSize: 10);
        final window = Window(width: 200, height: 200, content: view);
        view.focus();
        view.document.buffer.selection = const TextSelection(
          baseOffset: 1,
          extentOffset: 5,
        );
        await window.show();

        window.dispatchTextEditing('中文');

        expect(view.document.text, 'abcdef');

        final renderer = RecordingDrawingContext();
        window.renderFrame(renderer);
        expect(
          renderer.commands.whereType<DrawTextCommand>().map((e) => e.text),
          contains('a中文f'),
        );
      },
    );

    test('the commit puts the text into the document', () {
      final view = TextView(document: _documentOf(['abcdef']), fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      view.focus();
      view.document.buffer.selection = const TextSelection(
        baseOffset: 1,
        extentOffset: 5,
      );

      window.dispatchTextEditing('中文');
      window.dispatchTextInput('中文');

      expect(view.document.text, 'a中文f');
      expect(view.hasComposition, isFalse);
      expect(view.compositionText, isEmpty);
      expect(view.compositionSelection, isNull);
      expect(view.caretOffset, 3);
    });

    test('the empty editing event drops the composed text', () {
      final view = TextView(document: _documentOf(['abc']), fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      view.focus();
      view.document.buffer.moveCaret(1);

      window.dispatchTextEditing(
        'test',
        compositionStart: 1,
        compositionLength: 2,
      );
      window.dispatchTextEditing('');

      expect(view.hasComposition, isFalse);
      expect(view.compositionSelection, isNull);
      expect(view.document.text, 'abc');
    });

    test('the keys belong to the input method while it composes', () {
      final view = TextView(document: _documentOf(['one two']), fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      view.focus();
      view.document.buffer.moveCaret(3);

      window.dispatchTextEditing('かん');
      window.dispatchKeyDown('enter');
      window.dispatchKeyDown('backspace');

      expect(view.document.text, 'one two');
      expect(view.document.blocks.length, 1);
      expect(view.hasComposition, isTrue);
      expect(view.compositionText, 'かん');
    });

    test(
      'the composed text stands in the block that holds the caret',
      () async {
        final view = TextView(
          document: _documentOf(['one', 'two']),
          fontSize: 10,
        );
        final window = Window(width: 200, height: 200, content: view);
        view.focus();
        view.document.buffer.moveCaret(4);
        await window.show();

        window.dispatchTextEditing('かな');

        final renderer = RecordingDrawingContext();
        window.renderFrame(renderer);
        final texts = renderer.commands
            .whereType<DrawTextCommand>()
            .map((e) => e.text)
            .toList();
        expect(texts, contains('one'));
        expect(texts, contains('かなtwo'));
      },
    );

    test('the loss of the focus drops the composed text', () {
      final view = TextView(document: _documentOf(['abc']), fontSize: 10);
      final button = Button();
      final window = Window(
        width: 200,
        height: 200,
        content: StackPanel(children: [view, button]),
      );
      window.updateLayout();
      view.focus();

      window.dispatchTextEditing(' composing');
      button.focus();

      expect(view.hasComposition, isFalse);
      expect(view.document.text, 'abc');
    });

    test('the press drops the composed text and places the caret', () {
      final view = TextView(document: _documentOf(['one two']), fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      view.focus();
      view.document.buffer.moveCaret(3);

      window.dispatchTextEditing('かな');
      window.dispatchPointerDown(const Point(20, 5));
      window.dispatchPointerUp(const Point(20, 5));

      expect(view.hasComposition, isFalse);
      expect(view.document.text, 'one two');
    });

    test('the control that may not be changed composes nothing', () {
      final view = TextView(
        document: _documentOf(['abc']),
        fontSize: 10,
        readOnly: true,
      );
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      view.focus();
      view.document.buffer.moveCaret(1);

      window.dispatchTextEditing('かな');

      expect(view.hasComposition, isFalse);
      expect(view.document.text, 'abc');
    });

    test('the window hears where the caret stands', () async {
      final view = TextView(document: _documentOf(['one two']), fontSize: 10);
      final handler = _RecordingTextInputHandler();
      final window = Window(width: 200, height: 200, content: view)
        ..textInputHandler = handler;
      view.focus();
      view.document.buffer.moveCaret(3);
      await window.show();
      window.updateLayout();

      expect(handler.areas, isNotEmpty);
      expect(handler.areas.last.width, greaterThan(0));
      expect(handler.areas.last.height, greaterThan(0));
      expect(handler.cursors.last, greaterThan(0));
    });
  });
}
