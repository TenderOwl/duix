import 'package:duix/dui.dart';
import 'package:test/test.dart';

const _theme = Theme(
  name: 'test',
  styles: [
    Style<Label>(
      setters: [
        DuiSetter(
          Label.colorProperty,
          StateValue.constant(Color(0xFF111111)),
        ),
      ],
    ),
    Style<RadioButton<dynamic>>(
      setters: [
        DuiSetter(
          RadioButton.circleFillColorProperty,
          StateValue.constant(Color(0xFF121212)),
        ),
        DuiSetter(
          RadioButton.circleColorProperty,
          StateValue.constant(Color(0xFF222222)),
        ),
        DuiSetter(
          RadioButton.dotColorProperty,
          StateValue.constant(Color(0xFF333333)),
        ),
      ],
    ),
    Style<Slider>(
      setters: [
        DuiSetter(
          Slider.trackColorProperty,
          StateValue.constant(Color(0xFF444444)),
        ),
        DuiSetter(
          Slider.accentColorProperty,
          StateValue.constant(Color(0xFF555555)),
        ),
        DuiSetter(
          Slider.thumbColorProperty,
          StateValue.constant(Color(0xFF666666)),
        ),
      ],
    ),
    Style<ProgressBar>(
      setters: [
        DuiSetter(
          ProgressBar.trackColorProperty,
          StateValue.constant(Color(0xFF777777)),
        ),
        DuiSetter(
          ProgressBar.accentColorProperty,
          StateValue.constant(Color(0xFF888888)),
        ),
      ],
    ),
    Style<ScrollBar>(
      setters: [
        DuiSetter(
          ScrollBar.trackColorProperty,
          StateValue.constant(Color(0xFF999999)),
        ),
        DuiSetter(
          ScrollBar.thumbColorProperty,
          StateValue.constant(Color(0xFFAAAAAA)),
        ),
      ],
    ),
    Style<Separator>(
      setters: [
        DuiSetter(
          Separator.colorProperty,
          StateValue.constant(Color(0xFFBBBBBB)),
        ),
      ],
    ),
    Style<Border>(
      setters: [
        DuiSetter(
          Border.colorProperty,
          StateValue.constant(Color(0xFFCCCCCC)),
        ),
      ],
    ),
  ],
);

void main() {
  test('the theme paints the text of a label', () async {
    final label = Label(text: 'Themed');
    final window = Window(width: 200, height: 100, content: label)
      ..theme = _theme;
    await window.show();

    final renderer = RecordingDrawingContext();
    window.renderFrame(renderer);

    final text = renderer.commands.whereType<DrawTextCommand>().single;
    expect(text.color.value, 0xFF111111);
  });

  test('the theme paints the circle and the dot of a radio button', () async {
    final button = RadioButton<String>(value: 'a', text: 'A', isChecked: true);
    final window = Window(width: 200, height: 100, content: button)
      ..theme = _theme;
    await window.show();

    final renderer = RecordingDrawingContext();
    window.renderFrame(renderer);

    final paths = renderer.commands.whereType<DrawPathCommand>().toList();
    expect(paths, hasLength(3));
    expect(paths.first.paint.color.value, 0xFF121212);
    expect(paths[1].paint.color.value, 0xFF222222);
    expect(paths.last.paint.color.value, 0xFF333333);
  });

  test('the theme paints the track and the thumb of a slider', () async {
    final slider = Slider(value: 40);
    final window = Window(width: 200, height: 100, content: slider)
      ..theme = _theme;
    await window.show();

    final renderer = RecordingDrawingContext();
    window.renderFrame(renderer);

    final rects =
        renderer.commands.whereType<DrawRoundedRectCommand>().toList();
    expect(rects.first.paint.color.value, 0xFF444444);
    expect(rects.last.paint.color.value, 0xFF555555);

    final thumb = renderer.commands.whereType<DrawPathCommand>().single;
    expect(thumb.paint.color.value, 0xFF666666);
  });

  test('the theme paints the track and the filled part of a progress bar',
      () async {
    final bar = ProgressBar(value: 0.5);
    final window = Window(width: 200, height: 100, content: bar)
      ..theme = _theme;
    await window.show();

    final renderer = RecordingDrawingContext();
    window.renderFrame(renderer);

    final rects =
        renderer.commands.whereType<DrawRoundedRectCommand>().toList();
    expect(rects.first.paint.color.value, 0xFF777777);
    expect(rects.last.paint.color.value, 0xFF888888);
  });

  test('the theme paints the track and the thumb of a scroll bar', () async {
    final bar = ScrollBar(minimum: 0, maximum: 100, value: 30);
    final window = Window(width: 200, height: 100, content: bar)
      ..theme = _theme;
    await window.show();

    final renderer = RecordingDrawingContext();
    window.renderFrame(renderer);

    final rects = renderer.commands.whereType<DrawRectCommand>().toList();
    expect(rects.first.paint.color.value, 0xFF999999);
    expect(rects.last.paint.color.value, 0xFFAAAAAA);
  });

  test('the theme paints the line of a separator', () async {
    final separator = Separator();
    final window = Window(width: 200, height: 100, content: separator)
      ..theme = _theme;
    await window.show();

    final renderer = RecordingDrawingContext();
    window.renderFrame(renderer);

    final line = renderer.commands.whereType<DrawLineCommand>().single;
    expect(line.paint.color.value, 0xFFBBBBBB);
  });

  test('the theme paints the fill of a border', () async {
    final border = Border();
    final window = Window(width: 200, height: 100, content: border)
      ..theme = _theme;
    await window.show();

    final renderer = RecordingDrawingContext();
    window.renderFrame(renderer);

    final rect = renderer.commands.whereType<DrawRectCommand>().single;
    expect(rect.paint.color.value, 0xFFCCCCCC);
  });

  test('the constructor gives the color of the resting state', () {
    final label = Label(text: 'Themed', color: const Color(0xFF010203));

    expect(label.resolvedColor.value, 0xFF010203);
    expect(
      label.getValueSource(Label.colorProperty),
      DuiValueSource.local,
    );
  });

  test('the constructor gives the color of the text of a check box', () {
    final checkBox = CheckBox(text: 'one', color: const Color(0xFF040506));

    expect(checkBox.resolvedColor.value, 0xFF040506);
  });

  test('the default color of a label is the black of the palette', () {
    final label = Label(text: 'Themed');

    expect(label.resolvedColor.value, Colors.black.value);
    expect(
      label.getValueSource(Label.colorProperty),
      DuiValueSource.defaultValue,
    );
  });

  test('a control that cannot be used takes the color of that state', () {
    final button = RadioButton<String>(value: 'a', text: 'A', isChecked: true)
      ..isEnabled = false;

    expect(
      button.resolvedCircleColor.value,
      CheckableControl.disabledColor.value,
    );
    expect(
      button.resolvedDotColor.value,
      CheckableControl.disabledColor.value,
    );
  });

  test('the color of the text follows the state of the control', () {
    final label = Label(text: 'Themed')
      ..color = const StateValue(
        normal: Color(0xFF111111),
        hovered: Color(0xFF222222),
      );

    expect(label.resolvedColor.value, 0xFF111111);
    label.updatePointerOver(true);
    expect(label.resolvedColor.value, 0xFF222222);
  });
}
