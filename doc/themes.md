# Writing a theme

A theme describes the look of a program. It holds the values of the controls
in every state they can be in, the shape of the controls that have one, and
the named values that the program and the theme share.

A theme is a plain value. A theme package is an ordinary Dart package that
exports a theme or a function that builds one.

## What a theme holds

```dart
const myTheme = Theme(
  name: 'my-theme',
  tokens: {accentToken: Color(0xFF007AFF)},
  styles: [
    Style<Button>(
      setters: [
        DuiSetter(
          Button.backgroundProperty,
          StateValue(
            normal: Color(0xFFE5E5E5),
            hovered: Color(0xFFDCDCDC),
            pressed: Color(0xFFCFCFCF),
          ),
        ),
      ],
    ),
  ],
);
```

A theme holds three things:

- the **tokens**: named values that the program reads;
- the **styles**: the values that the controls of the program take;
- the **parent**: the theme that this theme continues.

## Tokens

A token is a named value of a theme. It is a constant, so a program and a
theme package that were compiled apart speak about the same token:

```dart
const accentToken = ThemeToken<Color>('my.accent');
```

The theme fills the token with a value, and the program reads it:

```dart
final accent = theme.token<Color>(accentToken);
```

A token that the theme does not have is looked up in the theme it continues,
so a theme that continues another one does not have to repeat its tokens.

A token is the way a program paints its own accents with the color of the
theme it uses:

```dart
status.color = StateValue.constant(
  theme.token<Color>(accentToken) ?? const Color(0xFF007AFF),
);
```

## Styles

A style is a set of setters for one type of control:

```dart
Style<Button>(
  setters: [
    DuiSetter(Button.backgroundProperty, StateValue.constant(color)),
    DuiSetter(Button.cornerRadiusProperty, 6.0),
    DuiSetter(Button.borderWidthProperty, 1.0),
  ],
)
```

A style of a theme reaches every control of its type that has no style of its
own. `Style<Button>` reaches the buttons and not the labels, and
`Style<Control>` reaches every control of the toolkit.

The setters of a style write the values into the properties of the control, so
a theme paints the same control that the program uses. The colors of the
controls are `StateValue<Color>`, so a theme tells how a control looks under
the pointer, under a pressed pointer, with the keyboard focus and while it
cannot be used.

The shape of a control is a property as well: the button, the text box, the
text area, the frame and the check box take the radius of their corners, the
color of the line around them and the width of that line.

## The order of the styles

The styles of a theme are applied in the order they come: a style that comes
later covers a style that came earlier. A style of the control itself and a
value that the program set are stronger than the theme, so a theme never
overrides the choice of the program.

The values of a control come from these layers, from the weakest to the
strongest:

```text
default < inherited < implicit < style < binding < local < animation
```

The layer of the theme is the implicit one: the values of the theme sit below
the style of the control and below the value that the program set.

## Where a theme comes from

The theme of a program is the theme of its window:

```dart
final window = Window(content: Button(content: Label(text: 'Go')))
  ..theme = myTheme;
```

An application sets the theme of all its windows in one place:

```dart
final application = Application(host: host, theme: myTheme);
```

A window that has a theme of its own keeps it. A part of the tree can have a
theme of its own too, and it covers the theme of its parent:

```dart
final panel = StackPanel()..theme = myOtherTheme;
```

## Extending a theme

A theme continues another theme through its parent. The styles of the parent
come first, so the styles of the theme itself cover the styles of the parent,
and the tokens of the parent are visible to the theme that continues it:

```dart
const myDarkTheme = Theme(
  name: 'my-dark',
  parent: myLightTheme,
  tokens: {accentToken: Color(0xFF0A84FF)},
  styles: [
    Style<Window>(
      setters: [
        DuiSetter(
          Window.backgroundProperty,
          StateValue.constant(Color(0xFF1E1E1E)),
        ),
      ],
    ),
  ],
);
```

A theme that continues the ready Aqua theme keeps everything that Aqua paints
and changes only what it names:

```dart
const myAquaTheme = Theme(
  name: 'my-aqua',
  parent: aquaDarkTheme,
  styles: [
    Style<Button>(
      setters: [
        DuiSetter(
          Button.backgroundProperty,
          StateValue.constant(Color(0xFF3A3A3A)),
        ),
      ],
    ),
  ],
);
```

## What a theme cannot do

A theme paints the values of the controls. It cannot change the look of a
control that draws its content itself, and it cannot replace the content of a
control. A program that wants another shape gives the control a template of
its own:

```dart
button.template = ControlTemplate<Button>(
  (control) => StackPanel(
    children: [ContentPresenter(control)],
  ),
);
```

A presenter shows the content of the control, so the template never takes it
away.

## The whole theme

A small theme that paints the window, the button and the text of the program:

```dart
import 'package:duix/dui.dart';

/// The accent color of the theme.
const accentToken = ThemeToken<Color>('my.accent');

/// The light theme of the program.
const myLightTheme = Theme(
  name: 'my-light',
  tokens: {
    accentToken: Color(0xFF007AFF),
  },
  styles: [
    Style<Window>(
      setters: [
        DuiSetter(
          Window.backgroundProperty,
          StateValue.constant(Color(0xFFECECEC)),
        ),
      ],
    ),
    Style<Control>(
      setters: [
        DuiSetter(
          Control.focusRingColorProperty,
          StateValue.constant(Color(0xFF007AFF)),
        ),
      ],
    ),
    Style<Button>(
      setters: [
        DuiSetter(
          Button.backgroundProperty,
          StateValue(
            normal: Color(0xFFE5E5E5),
            hovered: Color(0xFFDCDCDC),
            pressed: Color(0xFFCFCFCF),
            disabled: Color(0xFFEFEFEF),
          ),
        ),
        DuiSetter(Button.cornerRadiusProperty, 6.0),
        DuiSetter(
          Button.borderColorProperty,
          StateValue.constant(Color(0xFFCFCFCF)),
        ),
        DuiSetter(Button.borderWidthProperty, 1.0),
      ],
    ),
    Style<Label>(
      setters: [
        DuiSetter(
          Label.colorProperty,
          StateValue.constant(Color(0xFF000000)),
        ),
      ],
    ),
  ],
);

/// The dark theme of the program.
const myDarkTheme = Theme(
  name: 'my-dark',
  parent: myLightTheme,
  tokens: {
    accentToken: Color(0xFF0A84FF),
  },
  styles: [
    Style<Window>(
      setters: [
        DuiSetter(
          Window.backgroundProperty,
          StateValue.constant(Color(0xFF1E1E1E)),
        ),
      ],
    ),
    Style<Label>(
      setters: [
        DuiSetter(
          Label.colorProperty,
          StateValue.constant(Color(0xFFFFFFFF)),
        ),
      ],
    ),
  ],
);
```

A program uses the theme like this:

```dart
final window = Window(content: Button(content: Label(text: 'Go')))
  ..theme = myDarkTheme;
```

## Checklist

- Every color of the theme is a `StateValue<Color>`, so the theme tells how a
  control looks in every state.
- The shape of a control is a property, so the theme gives the control the
  radius of its corners and the line around it.
- A token is a constant with a name that says what it is.
- The theme that continues another one changes only what it names.
- The theme is checked by a test: the test builds a window with the theme and
  checks that the values of the controls came from the theme.

## Where the ready themes live

The package holds two ready themes in the style of Mac OS X: `aquaLightTheme`
and `aquaDarkTheme`. The `aquaTheme` function picks the theme of a mode, and
the `aquaAccentToken` token holds the accent color of the theme. They live in
`lib/src/aqua_theme.dart` and are a good model for a theme of your own.
