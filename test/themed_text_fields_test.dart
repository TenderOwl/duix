import 'package:duix/dui.dart';
import 'package:test/test.dart';

const _theme = Theme(
  name: 'fields',
  styles: [
    Style<TextBox>(
      setters: [
        DuiSetter(
          TextBox.colorProperty,
          StateValue.constant(Color(0xFF111111)),
        ),
        DuiSetter(
          TextBox.backgroundProperty,
          StateValue.constant(Color(0xFFEEEEEE)),
        ),
        DuiSetter(
          TextBox.selectionColorProperty,
          StateValue.constant(Color(0xFF222222)),
        ),
        DuiSetter(
          TextBox.caretColorProperty,
          StateValue.constant(Color(0xFF333333)),
        ),
        DuiSetter(
          TextBox.compositionColorProperty,
          StateValue.constant(Color(0xFF444444)),
        ),
        DuiSetter(
          TextBox.compositionUnderlineColorProperty,
          StateValue.constant(Color(0xFF555555)),
        ),
      ],
    ),
    Style<TextArea>(
      setters: [
        DuiSetter(
          TextArea.colorProperty,
          StateValue.constant(Color(0xFF666666)),
        ),
        DuiSetter(
          TextArea.backgroundProperty,
          StateValue.constant(Color(0xFF777777)),
        ),
      ],
    ),
  ],
);

void main() {
  test('the theme paints the text and the background of a text box', () async {
    final box = TextBox(text: 'Themed');
    final window = Window(width: 200, height: 100, content: box)
      ..theme = _theme;
    await window.show();

    final renderer = RecordingDrawingContext();
    window.renderFrame(renderer);

    final text = renderer.commands.whereType<DrawTextCommand>().single;
    expect(text.color.value, 0xFF111111);

    final background = renderer.commands.whereType<DrawRectCommand>().first;
    expect(background.paint.color.value, 0xFFEEEEEE);
  });

  test('the theme paints the selection of a text box', () async {
    final box = TextBox(text: 'abcdef')
      ..selection = const TextSelection(baseOffset: 1, extentOffset: 4);
    final window = Window(width: 200, height: 100, content: box)
      ..theme = _theme;
    box.focus();
    await window.show();

    final renderer = RecordingDrawingContext();
    window.renderFrame(renderer);

    final selection = _rectsOf(renderer, 0xFF222222);
    expect(selection, hasLength(1));
  });

  test('the theme paints the caret of a text box', () async {
    final box = TextBox(text: 'abcdef')..moveCaret(2);
    final window = Window(width: 200, height: 100, content: box)
      ..theme = _theme;
    box.focus();
    await window.show();

    final renderer = RecordingDrawingContext();
    window.renderFrame(renderer);

    final caret = _rectsOf(renderer, 0xFF333333);
    expect(caret, hasLength(1));
  });

  test('the theme paints the composition of a text box', () async {
    final box = TextBox(text: 'abcdef')..moveCaret(3);
    final window = Window(width: 200, height: 100, content: box)
      ..theme = _theme;
    box.focus();
    await window.show();
    window.dispatchTextEditing(
      'か',
      compositionStart: 0,
      compositionLength: 1,
    );

    final renderer = RecordingDrawingContext();
    window.renderFrame(renderer);

    expect(_rectsOf(renderer, 0xFF444444), hasLength(1));
    expect(_rectsOf(renderer, 0xFF555555), hasLength(1));
  });

  test('the theme paints the text and the background of a text area', () async {
    final area = TextArea(text: 'Themed');
    final window = Window(width: 200, height: 100, content: area)
      ..theme = _theme;
    await window.show();

    final renderer = RecordingDrawingContext();
    window.renderFrame(renderer);

    final text = renderer.commands.whereType<DrawTextCommand>().single;
    expect(text.color.value, 0xFF666666);

    final background = renderer.commands.whereType<DrawRectCommand>().first;
    expect(background.paint.color.value, 0xFF777777);
  });

  test('the style of a text box does not reach a text area', () async {
    const boxTheme = Theme(
      name: 'box',
      styles: [
        Style<TextBox>(
          setters: [
            DuiSetter(
              TextBox.colorProperty,
              StateValue.constant(Color(0xFF111111)),
            ),
          ],
        ),
      ],
    );
    final area = TextArea(text: 'Themed');
    final window = Window(width: 200, height: 100, content: area)
      ..theme = boxTheme;
    await window.show();

    expect(area.resolvedColor.value, 0xFF000000);
    expect(
      area.getValueSource(TextArea.colorProperty),
      DuiValueSource.defaultValue,
    );
  });

  test('the constructor gives the color of the text of a field', () {
    final box = TextBox(text: 'Themed', color: const Color(0xFF010203));

    expect(box.resolvedColor.value, 0xFF010203);
    expect(
      box.getValueSource(TextBox.colorProperty),
      DuiValueSource.local,
    );
  });

  test('the default color of the text of a field is the black of the palette',
      () {
    final box = TextBox(text: 'Themed');

    expect(box.resolvedColor.value, 0xFF000000);
    expect(
      box.getValueSource(TextBox.colorProperty),
      DuiValueSource.defaultValue,
    );
  });

  test('the color of the text of a field follows the state of the field', () {
    final box = TextBox(text: 'Themed')
      ..color = const StateValue(
        normal: Color(0xFF111111),
        hovered: Color(0xFF222222),
      );

    expect(box.resolvedColor.value, 0xFF111111);
    box.updatePointerOver(true);
    expect(box.resolvedColor.value, 0xFF222222);
  });

  test('a field that cannot be used takes the color of that state', () {
    final box = TextBox(text: 'Themed')
      ..color = const StateValue(
        normal: Color(0xFF111111),
        disabled: Color(0xFF999999),
      )
      ..isEnabled = false;

    expect(box.resolvedColor.value, 0xFF999999);
  });

  test('a setter of another type does not fit the color of a field', () {
    final theme = Theme(
      name: 'wrong',
      styles: [
        Style<TextBox>(
          setters: [
            DuiSetter(TextBox.colorProperty, 'not a color'),
          ],
        ),
      ],
    );
    final box = TextBox(text: 'Themed');
    final window = Window(width: 200, height: 100, content: box);

    expect(
      () => window.theme = theme,
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('cannot take a value of type'),
        ),
      ),
    );
  });
}

List<DrawRectCommand> _rectsOf(RecordingDrawingContext renderer, int color) =>
    renderer.commands
        .whereType<DrawRectCommand>()
        .where((command) => command.paint.color.value == color)
        .toList();
