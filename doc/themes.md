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

## The look of a control

A theme paints more than the colors of a control: it paints the body of the
control. The look of a control says how the body is filled — a gradient from
the top to the bottom, a shine on the upper half and a shadow under it:

```dart
Style<Button>(
  setters: [
    DuiSetter(
      Button.lookProperty,
      StateValue(
        normal: ControlLook(
          gradientTop: Color(0xFFFDFDFD),
          gradientBottom: Color(0xFFE0E0E0),
          gloss: 0.45,
          shadowColor: Color(0x33000000),
          shadowBlur: 2,
          shadowOffsetY: 1,
        ),
      ),
    ),
  ],
)
```

A gradient replaces the color of the body of the control, and a control without
a gradient keeps the color it has. The shine fades from the color of the look
at the top of the body to nothing at its middle, and the shadow falls under the
body.

Every control that paints a body of its own holds the look in its own property
— `Button.lookProperty`, `CheckBox.lookProperty`, `RadioButton.lookProperty`,
`Slider.lookProperty`, `TextBox.lookProperty` and so on. The property belongs
to the control and not to the base class, so a theme writes the look of every
control through the style of its own type.

The default button of the window is the exception to the rule: it paints the
color of its own, because the gradient of the theme would hide it. The pulse of
the button is then seen.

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

## A stylesheet of CSS

A theme may hold a stylesheet of CSS as well. The stylesheet names the controls
that it reaches by their type, by their id and by their classes, and it gives
their values to the same properties that the styles of the theme give:

```dart
final window = Window(content: content);
window.theme = Theme(
  name: 'my-css',
  css: CssStyleSheet.parse('''
    label {
      color: #333333;
      font-size: 14px;
    }

    button {
      look: linear-gradient(#ffffff, #dcdcdc) gloss(0.35) shadow(#00000040, 3, 0, 1);
      border-color: #a0a0a0;
      border-width: 1px;
      border-radius: 6px;
    }

    button:hover {
      look: linear-gradient(#f8f8f8, #d4d4d4);
    }

    #buyButton {
      background: #d0e6ff;
    }

    .danger {
      border-color: #cc4444;
    }
  '''),
);
```

The selector of a rule names a type of a control, an id or a class:

- a type reaches the control and every control that inherits from it, so
  `button` reaches the buttons and `control` reaches every control;
- an id reaches the element that holds it, and the id of an element is
  `element.styleId`;
- a class reaches every element that holds it, and the classes of an element
  are `element.cssClasses` — `addCssClass` and `removeCssClass` change the
  list, and the element takes the look of the rules of that class at once.

The window is a target of the rules as well: the type `window` names it, and
the rule gives the window the background of the page of the program.

The selector may name the ancestors of the control too. A space between the
parts of the selector means that the control stands inside the control of the
first part:

```css
button.intent-primary label {
  color: #ffffff;
}
```

The rule reaches the label that stands inside the button of the class
`intent-primary`, so a theme paints the text of a button by the intent of the
button. The state belongs to the control that the rule reaches: a rule cannot
name the state of an ancestor, because the values of the rules are laid on the
controls once, and the state of a control changes every frame.

A rule may name the state of the control: `:hover`, `:pressed`, `:focus` and
`:disabled`. The value of such a rule goes to the branch of that state in the
value of the property, and the branch starts from the value of the resting
state, so the parts that the resting rule named are still there.

The rules of a stylesheet are applied in the order they come, and the rule with
the greater weight has the last word: the rule of an id covers the rule of a
class, and the rule of a class covers the rule of a type. The values of a
stylesheet sit in the layer of the theme, so the value that the program set is
stronger than the rule that reaches it.

### The properties of a stylesheet

A stylesheet writes the properties of the toolkit:

| Property | The property of the control |
| --- | --- |
| `color` | the color of the text |
| `background` | the fill of the body |
| `border-color`, `border-width`, `border-radius` | the frame of the body |
| `font-size` | the size of the text |
| `font-family` | the family of the font of the text |
| `look` | the gradient, the shine and the shadow of the body |
| `padding` | the space inside the frame |
| `selection-color` | the fill of the chosen items |
| `hover-color` | the fill of the row under the pointer |
| `focus-ring-color`, `focus-ring-width` | the ring of the focus |
| `ellipsize` | the way the text is cut when it does not fit |
| `popup-background`, `popup-border-color`, `popup-border-width` | the surface of the popup of a field of a choice |
| `popup-text-color`, `popup-muted-color`, `popup-chosen-color`, `popup-chosen-background` | the text and the chosen value inside that popup |
| `arrow-size`, `arrow-color`, `arrow-border-color` | the arrow of a popup that points at the owner of it |
| `animation-duration` | the time a popup takes to come and to go |
| `animation-scale` | the size a popup has at the beginning of its animation |

The time of the animation is a time of CSS: `150ms`, `0.2s` or a plain
number of milliseconds. The size of the beginning of the animation is a plain
number: `0.85` means that the popup is a bit smaller while it comes.

Every control has its own properties as well: `box-fill-color` and
`check-mark-color` of a check box, `circle-color` and `dot-color` of a radio
button, `track-color` and `thumb-color` of a slider and of a switch, and so on.

A rule names a control by its type, and the type of a control is the name that
the stylesheet uses for it: `window`, `control`, `label`, `icon`, `button`,
`check-box`, `radio-button`, `switch`, `slider`, `progress-bar`, `separator`,
`border`, `text-box`, `text-area`, `combo-box`, `list-box`, `list-view`,
`tree-view`, `menu`, `menu-item`, `group-box`, `hyperlink`, `scroll-bar` and
`toast`. A rule may name the ancestors of a control as well, so the text of a
toast is painted by a rule of the toast:

```css
toast label.description {
  color: #5f6b7c;
  font-size: 13px;
}
```

The value of `ellipsize` is `none`, `start`, `middle` or `end`: the text that
does not fit is cut to one line, and the ellipsis takes the place of the lost
part — at the start of the text, in its middle or at its end. The value is
inherited, so a rule on a button reaches the text of its label:

```css
button.narrow label { ellipsize: end; }
```

The fill of the checked control is a property of its own, because the fill of
the resting control and the fill of the checked one are often two different
colors: `box-checked-fill-color` of a check box and
`circle-checked-fill-color` of a radio button. An empty value leaves the
checked control with the fill of the resting one.

The value of a color is a name, a hexadecimal color of three, four, six or
eight digits, or the functions `rgb` and `rgba`. The value of a number is a
number or a number with the unit `px`. The value of the look holds the terms
`linear-gradient` with the colors of the gradient, `gloss` with the share of
the shine, and `shadow` with the color, the softness and the shift of the
shadow.

The parser tells about a mistake of the stylesheet with a `CssException`.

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

A program that offers a light theme and a dark theme gives the window the
other theme, and the window repaints itself at once:

```dart
window.theme = isDark ? darkTheme : lightTheme;
```

The theme paints the background of the window and the look of every control,
and the text of a control takes the color of the theme in the same frame.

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

A theme paints the values of the controls and the look of their bodies. It
cannot change the content of a control, and it cannot change the shape of a
control that draws its content itself: a program that wants another shape gives
the control a template of its own:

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
- The look of the body of a control is a property as well, so the theme gives
  the body its gradient, its shine and its shadow.
- A token is a constant with a name that says what it is.
- The theme that continues another one changes only what it names.
- The theme is checked by a test: the test builds a window with the theme and
  checks that the values of the controls came from the theme.

## Where the ready themes live

The package holds two ready themes in the style of Mac OS X Jaguar:
`aquaLightTheme` and `aquaDarkTheme`. The `aquaTheme` function picks the theme
of a mode, and the `aquaAccentToken` token holds the accent color of the
theme. They live in `lib/src/aqua_theme.dart` and are a good model for a theme
of your own.

The themes of Jaguar paint the whole toolkit: the gradient of the body of a
control and the shine on it, the halo of Mac OS X around the focused control
(`Control.focusRingGlow`), the arrows of the scroll bar at one end of it
(`ScrollBar.showsArrows`) and the pulsing default button of the window
(`Button.isDefault`).

The package holds the theme of Blueprint as well: `blueprintLightTheme` and
`blueprintDarkTheme`. It lives in `lib/src/blueprint_theme.dart` and is a table
of styles of CSS, so the whole theme is a piece of text that a program can read
and change. The palette of the theme is `BlueprintPalette`, and the
`blueprintAccentToken` token holds the accent color of the theme.

## The theme of Blueprint

The theme of Blueprint paints the toolkit the way Blueprint 6 paints it: the
light gray page, the white cards and fields, the flat buttons with a thin frame
and a shadow under them, and the blue of the primary intent for everything that
is chosen or filled.

The theme is a table of styles of CSS:

```dart
final blueprintLightTheme = Theme(
  name: 'blueprint-light',
  tokens: {blueprintAccentToken: BlueprintPalette.blue3},
  css: CssStyleSheet.parse(_lightStylesheet),
);
```

The class of a control names its intent, and the rules of the class paint the
control by that intent:

```dart
final save = Button(content: Label(text: 'Save'))
  ..addCssClass('intent-primary');
```

The rules of the intents of the theme are these:

| Class | The button |
| --- | --- |
| `intent-primary` | blue, with a white text |
| `intent-success` | green, with a white text |
| `intent-warning` | light orange, with a black text |
| `intent-danger` | red, with a white text |

A button without a class is the button of the default intent: the light fill of
the palette, the thin frame and the shadow under it.

The variant of a button says how the theme paints its body, and the theme holds
the rules of the three variants of Blueprint:

| Variant | The button |
| --- | --- |
| `ButtonVariant.solid` | the fill of the theme, its frame and the shadow under it |
| `ButtonVariant.outline` | no fill, the frame of the theme and no shadow |
| `ButtonVariant.minimal` | no fill, no frame and no shadow |

The variant is a class of CSS (`variant-outline`, `variant-minimal`), so the
button takes the class of its variant by itself and the theme decides how the
variant looks:

```dart
final save = Button(
  content: Label(text: 'Save'),
  variant: ButtonVariant.outline,
)..addCssClass('intent-primary');
```

The button above has no fill, the blue frame of the primary intent and its blue
text. The theme names the intent and the variant in one rule
(`button.intent-primary.variant-outline`), and such a rule names the whole body
of the button, so it is heavier than the rule of the intent and the rule of the
variant apart, and the order of the rules in the sheet does not matter.

The shape of the frame is a thing of its own: the radius of the corners is the
property `cornerRadius` of the button, and the theme paints it through the
rule `border-radius`. The style and the shape of a button are different things,
as they are in GTK.

The colors of Blueprint are mixed with `color-mix` and `oklch`, and the parser
of the toolkit takes plain colors, so the theme holds the colors that the mixes
come to. The palette of the theme is the palette of Blueprint 6, so a program
that draws a control of its own paints it with the colors of the palette:

```dart
final own = Border(
  color: BlueprintPalette.white,
  borderColor: BlueprintPalette.gray1,
);
```

The theme paints the colors and the shape of the controls, but the size of a
control belongs to the control itself: the button of the toolkit keeps its own
padding, so it is taller than the button of Blueprint.

The toast is a card of the theme: the white body with the thin frame and the
shadow under it in the light mode, and the dark body with the same frame in the
dark mode. The title of the toast stands above its description, and the
description is grayer than the title. The button of the action keeps the blue
text of the primary intent and no fill, and the sign that closes the toast is
gray:

```css
toast {
  background: #ffffff;
  border-color: rgba(17, 20, 24, 0.1);
  border-width: 1px;
  border-radius: 12px;
  padding: 12px;
  look: shadow(#00000026, 8, 0, 2);
}
```

The dark theme paints the same controls the way Blueprint paints them in the
dark mode: the black page, the dark cards and fields, and the light blue of
the primary intent for the ring of the focus and for the links. The
`blueprintTheme` function picks the theme of a mode:

```dart
final window = Window(content: content)
  ..theme = blueprintTheme(isDark: true);
```
