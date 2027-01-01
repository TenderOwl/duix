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

A theme holds four things:

- the **tokens**: named values that the program reads;
- the **styles**: the values that the controls of the program take;
- the **parent**: the theme that this theme continues;
- the **scale**: the steps that the spacing of the theme is limited to.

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
the button is then seen. A theme that wants the default button to look like the
rest of its controls gives it a look of its own:

```dart
Style<Button>(
  setters: [
    DuiSetter(
      Button.defaultButtonLookProperty,
      StateValue(
        normal: ControlLook(
          gradientTop: Color(0xFF0087FD),
          gradientBottom: Color(0xFF0070E5),
          highlightWidth: 1,
          highlightColor: Color(0x59FFFFFF),
        ),
      ),
    ),
    DuiSetter(Button.defaultButtonBorderColorProperty, StateValue.constant(Color(0xFF0058BF))),
    DuiSetter(Button.pulseStrengthProperty, 0.0),
  ],
)
```

`highlightWidth` and `highlightColor` paint the light line along the top edge
of the body: the line stands inside the frame of the control, so a line of one
pixel is seen next to a frame of one pixel and not under it. `pulseStrength`
is the share of the white that the pulse of the default button mixes into its
fill; zero takes the pulse away, and the button then keeps the colors of the
theme.

The text of the default button stands on its fill, so a theme that paints the
default button with a fill of its own gives the text a color of its own too.
The button holds the class `default-button` while it is the default button of
the solid variant and can be used, and a rule of CSS reaches the text and the
icon inside it:

```css
button.default-button label {
  color: #ffffff;
}

button.default-button icon {
  color: #ffffff;
}
```

A button that cannot be used holds no class, so the text of a disabled default
button keeps the color of the theme. The class is the way the intents of
Blueprint reach the text of their buttons as well, so a theme that paints an
accent button with the class of the program adds its own class the same way.

## The text of a control that cannot be used

The state of a control belongs to the control itself: the label inside a
disabled button still holds the state of a control that can be used, so a
`StateValue` with a disabled branch of its own reaches the label of a checkbox
but not the text of a button. Every element that cannot be used holds the class
`is-disabled` (`UIElement.disabledCssClass`) instead, and a rule of CSS reaches
the text and the icon inside it:

```css
.is-disabled label {
  color: #a0a5ad;
}

.is-disabled icon {
  color: #a0a5ad;
}
```

A control that takes its state from something else, like a button or a row of a
menu that follows the command of the program, holds the class as well: the
class follows `isEnabled`, and the control updates it when its command changes.
A disabled default button holds `is-disabled` and no `default-button`, so its
text is muted and its fill is the disabled fill of the theme.

## The metrics and the volume of a button

A button of a desktop is as high as the style says whatever the height of its
text is, so a theme gives the button a height of its own with
`Button.minHeightProperty`. The content then stands in the middle of the
button, and the padding of the button stays on the grid. The size and the
weight of the text come from a rule of CSS:

```dart
Style<Button>(
  setters: [
    DuiSetter(Button.minHeightProperty, 28.0),
    DuiSetter(
      Button.paddingProperty,
      const EdgeInsets.symmetric(horizontal: Spacing.s12, vertical: Spacing.s4),
    ),
  ],
)
```

```css
button label {
  font-size: 13px;
  font-weight: 500;
}
```

`font-weight` takes a number from 1 to 1000 or one of the names `normal` and
`bold`. A font that has no face of the weight takes the closest one it has, so
a weight of 500 shows as the regular face when the font of the system has no
medium one.

A white button on a white card holds its volume with three things: a fill that
runs from the white itself to a step away from it, a contact shadow that is
small and close under its lower edge, and a lower edge of the outline that is
darker than the upper one. The lower edge is
`Button.borderBottomColorProperty`, and the default button takes
`Button.defaultButtonBorderBottomColorProperty`. Both are empty by default, so
an outline keeps one color all the way around until a theme says otherwise.

A button that cannot be used loses its volume: the look of the disabled state
draws no gradient and no shadow, the fill is almost transparent, so the surface
under the button shows through it, and the line around the button is barely
there.

The thumb of a slider is white on a white card, so the theme gives it a line
that stands inside its edge and a shadow that is small and close: the thumb is
the only part of the slider that stands above the surface. The line is
`Slider.thumbBorderColorProperty` with the width of
`Slider.thumbBorderWidthProperty` — both are empty by default, so a slider
without a theme draws no line — and the shadow comes from the look of the
slider. The palette holds the two colors as `thumbBorder` and `thumbShadow`.

The text of a combo box follows the theme as well: the placeholder takes the
color of `ComboBox.colorProperty`, so it takes the color of the theme and the
color of the state of the field instead of a color of its own. The item that
shows the choice is a child of the field itself, so it takes the theme of the
window as well, and it changes its color when the theme of the window changes.

## The rows of a list

The rows of a list and of a tree are plates: the chosen row and the row under
the pointer stand on a plate that keeps away from the edges of the list, and
the corners of the plate are rounded. A theme tells how the plate looks with
four values:

| Value | What it is |
|---|---|
| `rowHeight` | The least height of a row. |
| `rowMargin` | The room between the edge of a row and the plate of the row. |
| `rowRadius` | The radius of the corners of the plate of the row. |
| `rowPadding` | The room between the plate of the row and the content of the row. |

The radius of the plate follows the rule of the concentric radius: a list box
of the radius 12 that keeps its rows 4 pixels away from its edge gives the
rows the radius 8. A theme that wants a radius of its own sets it, and the
value of the theme wins over the concentric one.

The three states of a row are told apart by three colors:

- the row under the pointer takes `hoverColor`, a neutral color that is
  barely there;
- the chosen row of a list that holds the focus takes the `focused` branch of
  `selectionColor`, the accent of the theme;
- the chosen row of a list that does not hold the focus takes the resting
  branch of `selectionColor`, a neutral gray, so the screen does not show two
  accents at once.

The text of the chosen row of a list that holds the focus takes the color of
the choice with a rule of CSS. The row of a list holds the class
`ListView.selectedCssClass`, so the rule reaches the text of the row:

```css
.is-selected {
  color: #3584e4;
}

.is-selected label {
  color: #3584e4;
}
```

The first rule reaches the text of a row that is a text itself, the second one
reaches the text that stands inside the row, as the row of a tree does.

A list box draws a line between its rows with `ListBox.separatorColorProperty`.
The line keeps `ListBox.separatorInset` pixels from the edges of the content of
the box, and it is left away under a row that stands out.

A tree draws a guide under every node that stands open with
`TreeView.guideColorProperty`. The guide stands under the marker of the node
and follows it down to the last row under it. The marker of a node turns a
quarter of a circle while the node opens and closes.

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

A value that equals the default of its property leaves no local value behind:
a control that was never set must not look like one that was set to the
default. A program that wants the default of a property on purpose — a ghost
button of a toolbar keeps the line of zero width and the empty look that the
theme would otherwise fill — writes an explicit local value:

```dart
button
  ..setLocalValue(Button.borderWidthProperty, 0.0)
  ..setLocalValue(Button.lookProperty, StateValue.constant(const ControlLook()));
```

## The scale of a theme

A theme that holds a scale keeps the interface whole without a designer: every
spacing of a control of that theme is a step of the scale. The steps of the grid
are 4, 8, 12, 16, 24 and 32 pixels, and zero stands for no spacing at all:

```dart
const myTheme = Theme(
  name: 'my-theme',
  scale: ThemeScale(),
  styles: [...],
);
```

The scale limits the properties that are measured by it — the padding of a
button, of a field, of a card and of a popup, the gap of a dialog, the room of
the cells of a table — and the spacing of the containers that hold no property,
like the spacing of a `StackPanel` or the margin of an element.

A value that the scale does not allow is a mistake of the program, and the
toolkit says so while it is developed: an assertion stops the program in the
debug build, and the release build takes the closest step instead, so a shipped
program never falls apart because of a padding. A theme without a scale limits
nothing, so the themes that were written before the scale keep every value they
hold.

## The concentric radius

Two rounded corners look concentric when their centers are the same point, and
that happens when the inner radius is the outer one without the distance between
the two edges. A card of the radius 12 that holds a button 4 pixels away from
its edge gives the button the radius 8.

The toolkit does that by itself for an element that has no radius of its own:
an element that stands inside a surface takes the radius of the nearest surface
around it without the room that lies between them. A value that the program set
wins — the program asked for that radius, and the element keeps it — and a
value that a theme gave wins as well, so a theme gives every control the radius
of a control and the surfaces still make the elements that carry no radius
concentric. The room around an element never takes the curve away from it: the
concentric radius is never below the radius of the element itself, and an inset
that is larger than the outer radius leaves square corners only on an element
that has no radius of its own.

The framed elements that pass their radius on are `Border`, `Surface` and
`Card`, `Dialog`, `Toast`, `TooltipCard`, `GroupBox`, `Menu` and `ListBox`.

## The smoothing of the corners

A corner with a radius is a quarter of a circle, and the bend of the curve
jumps at the place where the curve meets the side of the element. The eye sees
that jump as a small break on a large radius. A bigger smoothing makes the
corner a curve that goes on without a break in its bend, the way the squircle
of Figma does it, so a large shape looks softer and more whole.

The smoothing is a number from zero to one, and the toolkit keeps the steps
of it in `CornerSmoothing`:

| Value | What it is |
|---|---|
| `CornerSmoothing.none` | The corners are a quarter of a circle. |
| `CornerSmoothing.squircle` | The corners are curves of their own: the standard of Figma and of Apple. |

A theme gives the smoothing to the large shapes — the window, the card, the
popup and the dialog — with the property `cornerSmoothing` of every one of
them, and the small controls keep the plain round corner: a corner of a few
pixels is the same with and without the smoothing, and the small controls of a
program stand inside the large ones, where the gap of two round corners is
easier to keep even than the gap of two smooth ones.

```dart
Style<Surface>(
  setters: [
    DuiSetter(Surface.cornerRadiusProperty, Radii.r12),
    DuiSetter(Surface.cornerSmoothingProperty, CornerSmoothing.squircle),
  ],
);
```

The body of a shape, the line around it and the shine on it are made of the
same curve, so no gap shows between them in the corners.

## The ring of the focus

The ring of the focus says where the keyboard is. A theme says how it looks
with four properties of every control:

- `Control.focusRingColorProperty` — the color of the ring;
- `Control.focusRingWidthProperty` — the width of its line;
- `Control.focusRingGlowProperty` — the blur of the halo of Mac OS X. Zero
  draws a solid line, and a positive value draws the blurred outline of the
  shape around the control;
- `Control.focusRingOffsetProperty` — the distance between the edge of the
  control and the line of the ring. Zero draws the ring inside the bounds of
  the control, and a positive value draws it outside of them, so the ring never
  covers the drawing of the control.

A ring that stands outside of the bounds has no blur and no glow: it is a line
of the full width around the shape of the control, and the frame of the control
itself takes the accent in the state of the focus. The two lines together are
the ring of a modern desktop: a crisp ring around, an accent frame inside.

`Control.focusRingKeyboardOnlyProperty` keeps the ring for the keyboard. A
control that was clicked with the pointer then shows no ring around itself and
only keeps its frame, and the ring appears when the focus comes from a key
press.

## Shadows that are not cut

A shadow falls outside of the bounds of the control that casts it, so a frame
that repaints a part of the window has to know how far it reaches, or the shadow
is cut where the frame ends. Every element answers with `paintReach` — the
distance its own shadow and its halo of focus reach — and a container answers
with `subtreePaintMargin`, the largest reach inside it. The damaged region of a
window, the culling of a frame and the clip of the toasts are built from those
two numbers, so a theme may give a control a shadow as soft and as wide as it
likes: the shadow is never cut.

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
| `focus-ring-color`, `focus-ring-width`, `focus-ring-offset` | the ring of the focus |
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

An application that names no theme takes the light theme of Tactile, so a
program that says nothing about its look still gets one that is whole. A program
that wants no theme at all sets the theme to null:

```dart
final application = Application(host: host)..theme = null;
```

`runApp` does the same for a window that has no theme of its own, and it takes a
theme of its own:

```dart
await runApp(window, theme: myTheme);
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

The package holds the theme of Tactile, the theme it uses by itself:
`tactileLightTheme` and `tactileDarkTheme`. The `tactileTheme` function picks
the theme of a mode. They live in `lib/src/tactile_theme.dart`, and the
`example/native_tactile_theme.dart` gallery shows every control in both modes.

The theme of Tactile is modern tactile minimalism, and it keeps four rules that
make an interface look whole without a designer:

- **A grid of four pixels.** The theme holds a `ThemeScale`, so every padding,
  gap and margin of its controls is a step of the grid.
- **Concentric corners.** A control takes the radius of the surface around it
  without the room between them, so a button 4 pixels inside a card of the
  radius 12 has the radius 8.
- **Three surfaces.** The palette of the theme is `TactilePalette`: the base
  surface of a window, the elevated surface of a card, a dialog and a popup, and
  the interactive surface of a button and of a field. Every other color follows
  from these three.
- **A soft shadow and a hairline.** Everything that stands above the content
  casts a shadow of the opacity 0.08 with the blur 16 to 24, and a line of one
  pixel stands around it, so the shape reads on a screen that shows no soft
  shadows.

The tokens of the theme are `tactileAccentToken`,
`tactileSurfaceBaseToken`, `tactileSurfaceElevatedToken`,
`tactileSurfaceInteractiveToken`, `tactileBorderToken`, `tactileTextToken`,
`tactileMutedTextToken` and `tactileShadowToken`.

### The layers of the dark theme

The dark theme is the hard one: a shadow is not seen on a dark canvas, so the
depth of the layers is built with the lightness of the color and not with a
shadow. The palette is computed in the OKLCH color space, so the gray of the
theme takes the hue of the accent with a chroma of 0.012 and the layers stand
a step away from each other by their lightness:

| Layer | Lightness | What it is |
|---|---|---|
| The sidebar | 0.15 | The deepest layer of the window: the glass of the sidebar. |
| The canvas | 0.18 | The surface the program works on. |
| The card | 0.215 | The group of the settings and the popups. |
| The control | 0.255 | The buttons and the fields that stand above the card. |

A card of the dark theme has a line of the white with the opacity 0.08 around
it and a highlight of the white with the opacity 0.14 along its upper edge, so
the card reads as a surface that catches the light. The rows inside a card
are told from each other by a line of the white with the opacity 0.06, which
stays quiet.

The hue of the accent is a number from 0 to 360, and 255 is the default. A
theme of another hue is built from the same rules:

```dart
final theme = tactileThemeWithHue(isDark: true, hue: 28);
final palette = TactilePalette.darkForHue(28);
```

The sidebar has a token of its own — `tactileSidebarToken` — so a program may
paint the bar over the sidebar with the fill of the theme.

The text on the accent of the theme is not a color of its own: the palette
computes it. A hue of 180 gives a light turquoise, and the white text on it
reads softly, so the palette measures the contrast of the white and of the
near-black against the fill of the button and keeps the one that stands out.
The fill of the default button of the dark theme keeps its lightness below 0.56,
so the white text on it stands out for every hue of the accent.

The contrast of two colors is the ratio of their relative luminance, and the
toolkit measures it by the formula of WCAG. Both helpers live in
`lib/src/color_space.dart` and both are exported by the package:

```dart
final luminance = relativeLuminance(palette.accent);
final ratio = contrastRatio(palette.accent, palette.onAccent);
```

The palette of the theme keeps the text of the accent only when it stands out:
the share of the text of the button of the accent is 3.0, and the color that
stands out better of the white and of the near-black wins.

### The chrome of an application

A window of a desktop stands on two surfaces: the **chrome** — the strip of the
tabs, the bar of the menu, the toolbar and the bar of the state — and the
**canvas** of the document, the white surface the program works on. The theme
of Tactile names the chrome with tokens of its own, so a program reads the
metrics and the colors of its strips from the theme it runs with:

| Token | What it names | Light |
|---|---|---|
| `tactileCanvasBaseToken` | The base surface of the chrome: the strip of the tabs, the bar of the menu and the bar of the state. | `0xFFF3F4F6` |
| `tactileHairlineDividerToken` | The line that tells the chrome from the canvas of the document. | `0x1F000000` |
| `tactileControlHoverToken` | The fill of a control of the chrome under the pointer. | `0x0F111418` |
| `tactileTextSecondaryToken` | The text of the chrome that stands back from the main text. | `0xFF5C6169` |
| `tactileCaptionSizeToken` | The size of the font of the captions of the chrome. | `11.5` |
| `tactileTabBarHeightToken` | The height of the strip of the tabs. | `34` |
| `tactileToolbarButtonSizeToken` | The side of a button of a toolbar. | `26` |
| `tactileStatusBarHeightToken` | The height of the bar of the state. | `24` |
| `tactilePopoverShadowColorToken` | The shadow under a popover: a menu and the card of a hint. | `0x1F000000` |
| `tactilePopoverShadowBlurToken` | The softness of that shadow. | `24` |
| `tactilePopoverShadowOffsetYToken` | The shift of that shadow. | `8` |

The styles of the theme paint the strips with those values: the strip of the
tabs stands on the base surface with a hairline under it, the chosen tab takes
the color of the canvas and has no line along its lower edge — the tab and the
canvas read as one piece of the window — and the bar of the state keeps its
height, the small font of a caption, a hairline along its top and 12 pixels of
room at both ends, so the last word of the bar never comes close to the round
corner of the window.

The hairline of the chrome is the black of the theme at 12 percent in the light
theme and the white of the theme at 12 percent in the dark one. A line that is
so thin has to be seen at all, and 12 percent is the share of the line around
the shapes of the theme of Adwaita, so the strips of the window read as strips
and not as a part of the canvas under them.

The palette holds the color of the destructive actions as `destructive`: it is
the red of the theme, dark enough to be read on the white of the light theme
and light enough to be read on the dark surface of the dark one. A button that
throws the work away keeps the body of a button of the theme and takes the
color only in its text, so the refusal of the program is readable and the
dialog keeps the calm of the theme.

The title bar of the window is a chrome too, and the theme paints it on the
base surface with a hairline under it. The bar of the theme of Tactile keeps a
height of 36 pixels, 10 pixels of room at both of its ends, 6 pixels between the
widgets of one slot, 12 pixels between the slots and 28 pixels of height for
the widgets that stand in it:

```dart
Style<HeaderBar>(
  setters: [
    DuiSetter(HeaderBar.backgroundProperty, palette.surfaceBase),
    DuiSetter(HeaderBar.bottomBorderColorProperty, palette.hairlineDivider),
    DuiSetter(HeaderBar.controlsDividerColorProperty, palette.hairlineDivider),
    DuiSetter(HeaderBar.heightProperty, 36.0),
    DuiSetter(HeaderBar.horizontalPaddingProperty, 10.0),
    DuiSetter(HeaderBar.itemSpacingProperty, 6.0),
    DuiSetter(HeaderBar.sectionGapProperty, 12.0),
    DuiSetter(HeaderBar.controlHeightProperty, 28.0),
  ],
);
```

The hairline under the title bar is one pixel thick and it runs across the
whole bar, from its left edge to its right edge, so it tells the bar from the
strip of the tabs under it without a break. A menu that opens over the bar hides
the part of the line under it, so the line and the menu read as one piece of the
window.

A thin line stands between the widgets of the end of the title bar and the
buttons of the window: the tools of the bar and the buttons of the window are
two groups of buttons, and the line tells them from each other. The line is
`controlsDividerOffset` pixels away from the last widget of the bar, it is
`controlsDividerHeight` pixels long, and it takes the hairline of the theme.

The buttons of the window follow the system the program runs on: macOS keeps
three round lights on the left of the bar, Windows keeps three flat buttons on
the right of it, and Linux keeps three round buttons on the right of it. The
round buttons of GNOME take the room of a circle, and the circle under the
pointer tells the user which button the pointer holds. The button that closes
the window takes the red of the theme, and the icon of it turns white while the
pointer holds it.

The theme names the room of the buttons: `controlsButtonSize` is the side of a
circle, `controlsButtonGap` is the room between two buttons, and
`controlsMargin` is the room between the buttons and the frame of the window.
The flat buttons of Windows take the whole height of the bar and touch the
frame of the window, so `controlsButtonWidth` is the width of one of them.

A dialog is a surface that stands above the content, so the theme paints it on
the elevated surface with a line around it and a shadow under it. The title of
the dialog is bigger than the text of it and half bold, and the room between
the parts of the dialog keeps the title near the text that it names and keeps
the buttons of the answer apart from the text:

```dart
Style<Dialog>(
  setters: [
    DuiSetter(Dialog.backgroundProperty, StateValue.constant(palette.surfaceElevated)),
    DuiSetter(Dialog.borderColorProperty, StateValue.constant(palette.border)),
    DuiSetter(Dialog.cornerRadiusProperty, Radii.r12),
    DuiSetter(Dialog.paddingProperty, const EdgeInsets.all(Spacing.s24)),
    DuiSetter(Dialog.titleFontSizeProperty, 16.0),
    DuiSetter(Dialog.titleFontWeightProperty, 600),
    DuiSetter(Dialog.titleGapProperty, Spacing.s8),
    DuiSetter(Dialog.actionsGapProperty, Spacing.s24),
    DuiSetter(Dialog.groupGapProperty, Spacing.s24),
    DuiSetter(Dialog.sheetCornerRadiusProperty, 16.0),
    DuiSetter(Dialog.handleColorProperty, palette.mutedText.withAlpha(0x59)),
    DuiSetter(Dialog.sheetShadowColorProperty, palette.popoverShadow),
  ],
);
```

A sheet of a dialog stands at the bottom of the window, so the theme paints it
in its own way: only its upper corners are round, the handle above them takes
the muted color of the theme at 35 percent, and the shadow under it falls up
and takes the shadow of a popup.

The scroll bar of the canvas of a document is a chrome too, but it floats over
the canvas: its track is invisible, and its thumb is a thin capsule of the
color of the text of the theme — the black of the theme at 22 percent, and at 38
percent under the pointer. The thumb is six pixels wide and it grows to eight
pixels under the pointer, so it keeps three pixels of the room of the bar on
both sides of it.

The title of a menu that stands out shows a plate, and the plate of the theme
of Tactile is a rounded one: its radius is six pixels, and it keeps four pixels
away from the edges of the strip that holds the bar of the menus. The menu of
the title opens four pixels below the strip, so the plate of the title and the
menu of it do not touch each other, and the two roundings — six pixels of the
plate and twelve pixels of the menu — stand beside each other.

The buttons of the window have a look of their own: they take the whole height
of the bar and stand at its edge, so they touch the frame of the window without
a room around them. The icon of a button is ten pixels wide and its line is 1.2
pixels thick, and the icon of a button that rests keeps the color of the text
of the theme. A button of the window under the pointer takes the black of the
theme at six percent (the white at eight percent in the dark theme), and the
button that closes the window takes the red of the system: `#C42B1C` under the
pointer and `#B22417` while the pointer holds it down, and its cross turns
white.

A window without the frame of the system rounds its corners by 12 pixels, and
the corners of it are curves of their own, so the window looks soft. A
hairline around it tells it from the desktop under it:

```dart
Style<Window>(
  setters: [
    DuiSetter(Window.cornerRadiusProperty, Radii.r12),
    DuiSetter(Window.cornerSmoothingProperty, CornerSmoothing.squircle),
    DuiSetter(Window.borderColorProperty, const Color(0x26000000)),
  ],
);
```

A bar that stands over the tabs of a window keeps no line of its own, because
the tabs have a line of their own: `HeaderBar.showBottomBorder` says it.

The rows of a menu keep a column of 20 pixels for the mark of their state with a
gap of 8 pixels while at least one row of the menu shows a mark, so the text of
every row stands on one line; a menu without such a row keeps no column, and
its text stands 10 pixels from the edge of the row. The line of a separator
starts where the text of the rows starts and keeps 4 pixels above and below
itself, and the widest text and the widest hotkey of a menu never come closer
than 24 pixels. The plate under the row that stands out lies 4 pixels inside
the row.

A tab keeps 12 pixels before its title and 8 pixels after its cross, the cross
is 9 pixels wide with a line of 1.2 pixels and stands 10 pixels after the
title, and a round plate of 16 pixels stands behind it while the pointer is
over the cross itself. A tab of the theme is never wider than 200 pixels and
never narrower than 60, and the chosen tab is never narrower than 96: a long
name of a file is cut with an ellipsis that ends 8 pixels before the cross, the
cross keeps its place at the end of the tab, and the hint of a tab that was cut
shows the whole title while the pointer rests on it.

A program reads the tokens and builds its own chrome with them:

```dart
final theme = window.theme ?? tactileLightTheme;
final size = theme.token(tactileToolbarButtonSizeToken) ?? 26;
final caption = theme.token(tactileCaptionSizeToken) ?? 11.5;
```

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
