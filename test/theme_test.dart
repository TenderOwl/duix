import 'dart:async';

import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// The token of the accent color of a theme.
const accentToken = ThemeToken<Color>('accent');

/// The token of the corner radius of a theme.
const radiusToken = ThemeToken<double>('radius');

const lightTheme = Theme(
  name: 'light',
  tokens: {
    accentToken: Color(0xFF3584E4),
  },
  styles: [
    Style<Button>(
      setters: [
        DuiSetter(
          Button.backgroundProperty,
          StateValue.constant(Color(0xFFEEEEEE)),
        ),
      ],
    ),
  ],
);

const darkTheme = Theme(
  name: 'dark',
  parent: lightTheme,
  styles: [
    Style<Button>(
      setters: [
        DuiSetter(
          Button.backgroundProperty,
          StateValue.constant(Color(0xFF303030)),
        ),
      ],
    ),
    Style<Switch>(
      setters: [
        DuiSetter(
          Switch.trackOnColorProperty,
          StateValue.constant(Color(0xFF7AB7F0)),
        ),
      ],
    ),
  ],
);

/// The theme of the controls that came to the theming later.
const controlsTheme = Theme(
  name: 'controls',
  styles: [
    Style<Label>(
      setters: [
        DuiSetter(
          Label.colorProperty,
          StateValue(
            normal: Color(0xFF111111),
            hovered: Color(0xFF222222),
          ),
        ),
      ],
    ),
    Style<RadioButton<dynamic>>(
      setters: [
        DuiSetter(
          RadioButton.circleColorProperty,
          StateValue.constant(Color(0xFF333333)),
        ),
        DuiSetter(
          RadioButton.dotColorProperty,
          StateValue.constant(Color(0xFF7AB7F0)),
        ),
        DuiSetter(
          RadioButton.colorProperty,
          StateValue.constant(Color(0xFF444444)),
        ),
      ],
    ),
    Style<Slider>(
      setters: [
        DuiSetter(
          Slider.trackColorProperty,
          StateValue.constant(Color(0xFF555555)),
        ),
        DuiSetter(
          Slider.accentColorProperty,
          StateValue.constant(Color(0xFF7AB7F0)),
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
          StateValue.constant(Color(0xFF7AB7F0)),
        ),
      ],
    ),
    Style<ScrollBar>(
      setters: [
        DuiSetter(
          ScrollBar.trackColorProperty,
          StateValue.constant(Color(0xFF888888)),
        ),
        DuiSetter(
          ScrollBar.thumbColorProperty,
          StateValue.constant(Color(0xFF999999)),
        ),
      ],
    ),
    Style<Separator>(
      setters: [
        DuiSetter(
          Separator.colorProperty,
          StateValue.constant(Color(0xFFAAAAAA)),
        ),
      ],
    ),
    Style<Border>(
      setters: [
        DuiSetter(
          Border.colorProperty,
          StateValue.constant(Color(0xFFBBBBBB)),
        ),
      ],
    ),
  ],
);

/// A host that only remembers that the window was shown.
final class _RecordingHost implements NativeHost {
  @override
  Future<void> showWindow(Window window) async {
    await window.show();
  }

  @override
  Future<void> closeWindow(Window window) async {
    window.close();
  }

  @override
  Future<void> runWindow(Window window) async {
    await showWindow(window);
  }
}

void main() {
  test('a token is the same token in every place it is written', () {
    expect(identical(accentToken, const ThemeToken<Color>('accent')), isTrue);
    expect(identical(accentToken, const ThemeToken<double>('accent')), isFalse);
  });

  test('a theme gives the value of its token', () {
    expect(lightTheme.token(accentToken), const Color(0xFF3584E4));
    expect(lightTheme.token(radiusToken), isNull);
  });

  test('a theme takes the token of the theme it continues', () {
    expect(darkTheme.token(accentToken), const Color(0xFF3584E4));
    expect(darkTheme.token(radiusToken), isNull);
  });

  test('the styles of the parents come before the styles of the theme', () {
    expect(lightTheme.allStyles, hasLength(1));
    expect(darkTheme.allStyles, hasLength(3));
    expect(darkTheme.allStyles.first.targetType, Button);
    expect(darkTheme.allStyles.last.targetType, Switch);
  });

  test('the styles of a theme reach the controls of their type', () {
    final window = Window(content: Button());
    final button = window.content! as Button;

    expect(
      button.getValueSource(Button.backgroundProperty),
      DuiValueSource.defaultValue,
    );

    window.theme = lightTheme;

    expect(
      button.getValueSource(Button.backgroundProperty),
      DuiValueSource.implicit,
    );
    expect(button.resolvedBackground, const Color(0xFFEEEEEE));
  });

  test('a style of a theme does not reach a control of another type', () {
    final window = Window(
      content: StackPanel(
        children: [Button(), CheckBox()],
      ),
    );
    final panel = window.content! as StackPanel;
    final button = panel.children[0] as Button;
    final checkBox = panel.children[1] as CheckBox;

    window.theme = lightTheme;

    expect(button.resolvedBackground, const Color(0xFFEEEEEE));
    expect(
      checkBox.getValueSource(CheckBox.checkMarkColorProperty),
      DuiValueSource.defaultValue,
    );
  });

  test('a style of the control wins over the style of the theme', () {
    final button = Button()
      ..style = Style<Button>(
        setters: [
          DuiSetter(
            Button.backgroundProperty,
            StateValue.constant(Color(0xFF00FF00)),
          ),
        ],
      );
    final window = Window(content: button);

    window.theme = lightTheme;

    expect(
      button.getValueSource(Button.backgroundProperty),
      DuiValueSource.style,
    );
    expect(button.resolvedBackground, const Color(0xFF00FF00));
  });

  test('a value that the program set wins over the style of the theme', () {
    final button = Button()
      ..background = const StateValue.constant(Color(0xFF0000FF));
    final window = Window(content: button);

    window.theme = lightTheme;

    expect(
      button.getValueSource(Button.backgroundProperty),
      DuiValueSource.local,
    );
    expect(button.resolvedBackground, const Color(0xFF0000FF));
  });

  test('a new theme replaces the styles of the old one', () {
    final window = Window(content: Button());
    final button = window.content! as Button;

    window.theme = lightTheme;
    expect(button.resolvedBackground, const Color(0xFFEEEEEE));

    window.theme = darkTheme;
    expect(button.resolvedBackground, const Color(0xFF303030));

    window.theme = null;
    expect(
      button.getValueSource(Button.backgroundProperty),
      DuiValueSource.defaultValue,
    );
    expect(
        button.resolvedBackground,
        Button.defaultBackground.resolve(
          const WidgetState(),
        ));
  });

  test('a style of a parent theme is covered by the style of the theme', () {
    final window = Window(content: Button());
    final button = window.content! as Button;

    window.theme = darkTheme;

    expect(button.resolvedBackground, const Color(0xFF303030));
  });

  test('a child element follows the theme of its parent', () {
    final button = Button();
    final panel = StackPanel(children: [button]);
    final window = Window(content: panel);

    window.theme = lightTheme;

    expect(button.theme, same(lightTheme));
    expect(button.resolvedBackground, const Color(0xFFEEEEEE));
  });

  test('an element with a theme of its own keeps it', () {
    final button = Button();
    final panel = StackPanel(children: [button]);
    final window = Window(content: panel);

    window.theme = lightTheme;
    button.theme = darkTheme;

    expect(button.theme, same(darkTheme));
    expect(button.resolvedBackground, const Color(0xFF303030));
    expect(panel.theme, same(lightTheme));
  });

  test('an element without a theme follows the theme of the window again', () {
    final button = Button();
    final window = Window(content: button);

    window.theme = lightTheme;
    button.theme = null;

    expect(button.theme, same(lightTheme));
    expect(button.resolvedBackground, const Color(0xFFEEEEEE));
  });

  test('a new theme takes the style away from the controls it does not style',
      () {
    final window = Window(
      content: StackPanel(
        children: [Button(), Switch()],
      ),
    );
    final panel = window.content! as StackPanel;
    final button = panel.children[0] as Button;
    final bluetooth = panel.children[1] as Switch;

    window.theme = darkTheme;
    expect(
      bluetooth.getValueSource(Switch.trackOnColorProperty),
      DuiValueSource.implicit,
    );

    // The light theme has no style for the switch, so the switch keeps the
    // colors of its own.
    window.theme = lightTheme;
    expect(
      bluetooth.getValueSource(Switch.trackOnColorProperty),
      DuiValueSource.defaultValue,
    );
    expect(
      button.getValueSource(Button.backgroundProperty),
      DuiValueSource.implicit,
    );
  });

  test('the theme reaches the text of a label', () {
    final window = Window(content: Label(text: 'Themed'));
    final label = window.content! as Label;

    window.theme = controlsTheme;

    expect(
      label.getValueSource(Label.colorProperty),
      DuiValueSource.implicit,
    );
    expect(label.resolvedColor, const Color(0xFF111111));
  });

  test('the theme reaches the circle and the dot of a radio button', () {
    final button = RadioButton<String>(value: 'a', text: 'A');
    final window = Window(content: button);

    window.theme = controlsTheme;

    expect(
      button.getValueSource(RadioButton.circleColorProperty),
      DuiValueSource.implicit,
    );
    expect(
      button.getValueSource(RadioButton.dotColorProperty),
      DuiValueSource.implicit,
    );
    expect(button.resolvedCircleColor, const Color(0xFF333333));
    expect(button.resolvedDotColor, const Color(0xFF7AB7F0));
    expect(button.resolvedColor, const Color(0xFF444444));
  });

  test('the theme reaches the track and the thumb of a slider', () {
    final slider = Slider(value: 40);
    final window = Window(content: slider);

    window.theme = controlsTheme;

    expect(
      slider.getValueSource(Slider.trackColorProperty),
      DuiValueSource.implicit,
    );
    expect(
      slider.getValueSource(Slider.accentColorProperty),
      DuiValueSource.implicit,
    );
    expect(
      slider.getValueSource(Slider.thumbColorProperty),
      DuiValueSource.implicit,
    );
    expect(slider.resolvedTrackColor, const Color(0xFF555555));
    expect(slider.resolvedAccentColor, const Color(0xFF7AB7F0));
    expect(slider.resolvedThumbColor, const Color(0xFF666666));
  });

  test('a state of a control takes the color of that state', () {
    final label = Label(text: 'Themed');
    final window = Window(content: label);

    window.theme = controlsTheme;
    window.updateLayout();
    expect(label.resolvedColor, const Color(0xFF111111));

    window.dispatchPointerMove(Point(1, 1));
    expect(label.resolvedColor, const Color(0xFF222222));
  });

  test('a control that cannot be used takes the color of that state', () {
    final slider = Slider(value: 40)..isEnabled = false;

    expect(slider.resolvedTrackColor, Slider.disabledTrackColor);
    expect(slider.resolvedAccentColor, Slider.disabledAccentColor);
    expect(slider.resolvedThumbColor, Slider.disabledThumbColor);
  });

  test('a theme can give a control a color of the disabled state', () {
    const theme = Theme(
      styles: [
        Style<Slider>(
          setters: [
            DuiSetter(
              Slider.trackColorProperty,
              StateValue(
                normal: Color(0xFF555555),
                disabled: Color(0xFF777777),
              ),
            ),
          ],
        ),
      ],
    );
    final slider = Slider(value: 40);
    final window = Window(content: slider);

    window.theme = theme;
    expect(slider.resolvedTrackColor, const Color(0xFF555555));

    slider.isEnabled = false;
    expect(slider.resolvedTrackColor, const Color(0xFF777777));
  });

  test('the theme reaches the track and the filled part of a progress bar', () {
    final bar = ProgressBar(value: 0.5);
    final window = Window(content: bar);

    window.theme = controlsTheme;

    expect(
      bar.getValueSource(ProgressBar.trackColorProperty),
      DuiValueSource.implicit,
    );
    expect(
      bar.getValueSource(ProgressBar.accentColorProperty),
      DuiValueSource.implicit,
    );
    expect(bar.resolvedTrackColor, const Color(0xFF777777));
    expect(bar.resolvedAccentColor, const Color(0xFF7AB7F0));
  });

  test('the theme reaches the track and the thumb of a scroll bar', () {
    final bar = ScrollBar(minimum: 0, maximum: 100, value: 30);
    final window = Window(content: bar);

    window.theme = controlsTheme;

    expect(
      bar.getValueSource(ScrollBar.trackColorProperty),
      DuiValueSource.implicit,
    );
    expect(
      bar.getValueSource(ScrollBar.thumbColorProperty),
      DuiValueSource.implicit,
    );
    expect(bar.resolvedTrackColor, const Color(0xFF888888));
    expect(bar.resolvedThumbColor, const Color(0xFF999999));
  });

  test('the theme reaches the line of a separator', () {
    final separator = Separator();
    final window = Window(content: separator);

    window.theme = controlsTheme;

    expect(
      separator.getValueSource(Separator.colorProperty),
      DuiValueSource.implicit,
    );
    expect(separator.resolvedColor, const Color(0xFFAAAAAA));
  });

  test('the theme reaches the fill of a border', () {
    final border = Border();
    final window = Window(content: border);

    window.theme = controlsTheme;

    expect(
      border.getValueSource(Border.colorProperty),
      DuiValueSource.implicit,
    );
    expect(border.resolvedColor, const Color(0xFFBBBBBB));
  });

  test('the theme of the application reaches the window', () async {
    final host = _RecordingHost();
    final application = Application(host: host, theme: lightTheme);
    final window = Window(content: Button());

    await application.run(window);

    expect(window.theme, same(lightTheme));
    expect(
      (window.content! as Button).resolvedBackground,
      const Color(0xFFEEEEEE),
    );
  });

  test('a window with a theme of its own keeps it', () async {
    final host = _RecordingHost();
    final application = Application(host: host, theme: lightTheme);
    final window = Window(content: Button())..theme = darkTheme;

    await application.run(window);

    expect(window.theme, same(darkTheme));
    expect(
      (window.content! as Button).resolvedBackground,
      const Color(0xFF303030),
    );
  });

  test('the theme of a theme package is a plain value', () {
    const packageTheme = Theme(
      name: 'package',
      tokens: {radiusToken: 8.0},
    );

    expect(packageTheme.token(radiusToken), 8.0);
    expect(packageTheme.name, 'package');
  });

  test('the values of a theme reach the parts of a control', () {
    final window = Window(content: Button());
    final button = window.content! as Button;

    window.theme = lightTheme;

    expect(button.background.resolve(button.state), const Color(0xFFEEEEEE));
  });
}
