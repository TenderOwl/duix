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
