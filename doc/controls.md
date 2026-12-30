# The widgets of the set

Every widget of the toolkit is listed here with the properties that matter
most. The page is a map, not a reference: `doc/usage.md` explains the
mechanics behind the properties, and the source of a widget holds the full
list of them.

## The base of the tree

| Widget | What it is |
|---|---|
| `UIElement` | The base of everything: the tree, the properties, the data context. |
| `Control` | A UI element with a state, a focus, the pointer and the keyboard. |
| `TemplatedControl` | A control whose look may be built by a template. |
| `ContentControl` | A control with one child. |
| `Panel` | A control with many children. |
| `ItemsControl<T>` | A control that shows items of a model. |
| `VirtualizingStackPanel<T>` | An items control that keeps only the items that are on the screen. |
| `Spacer` | An element that takes the free room of its panel. |

```dart
final items = ItemsControl<String>(
  itemsSource: const ['one', 'two'],
  itemTemplate: (item) => Label(text: item),
  spacing: 4,
);
```

`ItemsControl` takes `itemsSource`, `itemTemplate`, `keySelector`, `spacing`
and `padding`, and `rebuildItems()` builds the items again after a change of
the template. `VirtualizingStackPanel` adds `estimatedItemExtent` — the height
it assumes for an item it has not measured yet.

`Spacer` asks for the free room of the panel with `isExpanding = true`. A
control asks for the free room along one axis with `expandsHorizontally` and
`expandsVertically` — the `hexpand` and the `vexpand` of GTK — and
`isExpanding` asks for both axes at once.

## The look of the controls

A theme paints the body of a control: the gradient of its fill, the shine on
its upper half and the shadow under it. The look is a value of the control
itself — `Button.lookProperty`, `CheckBox.lookProperty`, `Slider.lookProperty`
and so on — and a theme writes it through the style of the type of the control:

```dart
DuiSetter(
  Button.lookProperty,
  StateValue.constant(
    ControlLook(
      gradientTop: Color(0xFFFDFDFD),
      gradientBottom: Color(0xFFE0E0E0),
      gloss: 0.45,
      shadowColor: Color(0x33000000),
      shadowBlur: 2,
      shadowOffsetY: 1,
    ),
  ),
);
```

A gradient replaces the color of the body of the control, and a control without
a gradient keeps the color it has.

The focus of a control is drawn by the base: `focusRingColor`, `focusRingWidth`,
`focusRingGlow` and `focusRingOffset` say how the ring looks. A glow above zero
draws the halo of Mac OS X around the control, outside of its bounds. An offset
above zero draws a solid line of the full width outside of the bounds, that
many pixels away from the edge of the control, so the ring never covers the
drawing of the control. The ring follows the shape of the control: a button and
a field draw a rounded one, a radio button and a slider draw a round one, and a
switch draws a capsule. `focusRingKeyboardOnly` keeps the ring for the
keyboard: a control that was clicked shows no ring around itself and only keeps
its frame, and the ring appears when the focus comes from a key press.

## Text

| Widget | What it is |
|---|---|
| `Label` | A text that stands in the tree. |
| `RichText` | A text whose parts have a look of their own. |
| `SelectableLabel` | A text that can be chosen and copied. |
| `Hyperlink` | A text that opens another place. |

```dart
Label(text: 'Hello', fontSize: 14, alignment: TextAlignment.center);

RichText(
  span: const TextSpan(
    text: 'The parts of a text have a look of their own: ',
    children: [
      TextSpan(text: 'bold', bold: true),
      TextSpan(text: ', '),
      TextSpan(text: 'a link', href: 'https://tenderowl.com'),
    ],
  ),
  onLinkActivated: (href) => open(href),
);

SelectableLabel(
  text: 'The text that can be chosen.',
  onSelectionChanged: () => print(label.selectedText),
);

Hyperlink(
  text: 'tenderowl.com',
  isUnderlined: true,
  onClick: () => open('https://tenderowl.com'),
);
```

`Label` holds `text`, `fontSize`, `fontWeight`, `fontFamily`, `color` and
`alignment`. The weight of the font is a number from 1 to 1000 — 400 is the
weight of a text that rests, 500 the weight of a text that stands out a little
and 700 the weight of a bold text — and a font that has no face of the weight
takes the closest one it has. The `fontFamily` names the family of the font:
a family of a monospaced font gives every digit the same width, so a text whose
numbers change — the place of the caret in a bar of the state — does not jump.
`Hyperlink` holds
`text`, `fontSize`, `color` and `isUnderlined`; it takes the focus, the click
and the Space and Enter keys call it.

`RichText` holds `span`, `fontSize`, `color` and `alignment`. The `span` is a
tree of `TextSpan`: every span holds the text of its part and the look of that
part. A span under another span takes the look of the span that holds it, so a
span only tells what it changes: `bold`, `italic` and `underline` answer `true`,
`false` or nothing, and nothing means "the same as the span above". The `color`
of a span wins over the color of the control. A span with a `href` is a link: a
click on it calls `onLinkActivated` with the target of the link, and the pointer
stands over the link as the hand. `parts` gives the parts of the text, and
`text` gives the text of the tree. The control is one node of the tree of the
semantics, and its name is the whole text of the tree: the links of the text are
not separate nodes of it yet.

`SelectableLabel` holds `text`, `fontSize`, `color`, `selectionColor` and
`caretColor`. The pointer chooses a part of the text, the choice stands under
the text, and the label takes the focus, so the keyboard reaches it: `Ctrl+A`
chooses the whole text, `Ctrl+C` puts the chosen text into the clipboard, and
`Ctrl+Insert` copies it too. The choice is a `TextSelection` in the offsets of
the code units of UTF-16, the same way the choice of a field of text is, and
`selectedText` gives the chosen text itself.

A text that does not fit its room can be cut. `ellipsize` is `Ellipsize.none`
(the default), `Ellipsize.start`, `Ellipsize.middle` or `Ellipsize.end`, and
the ellipsis takes the place of the part that is lost: at the start of the
text, in its middle or at its end. The cut text stands on one line, so a long
text does not grow the control. The value is inherited: a button that names a
mode cuts the text of its label, and a label with a mode of its own keeps it.

The text of a control never leaves the control. A text that does not fit the
room of its control is cut by the edge of the control: a label whose text
takes more lines than the label has keeps the lines that fit and loses the
rest, and the text never stands over the content around it. A control that
names an ellipsis cuts the text with the ellipsis in place of the part it
lost, and a control that names none cuts it by the edge.

The same holds for the rows and the columns of a panel: a child that does not
fit takes the room that is left of the others, and the children after it take
none, so nothing stands outside of the panel.

## Buttons and switches

| Widget | What it is |
|---|---|
| `Button` | A button that does something when it is pressed. |
| `CheckBox` | A box that is checked or not. |
| `RadioButton<T>` | A button of a group, where one button is checked at a time. |
| `RadioGroup<T>` | The group that holds the choice of its buttons. |
| `Switch` | A switch that is on or off. |

```dart
Button(content: Label(text: 'Go'), onClick: () => go());

CheckBox(text: 'Show the hidden', isChecked: false, onChanged: (value) {});

RadioGroup<String>(
  selectedValue: 'day',
  onChanged: (value) {},
  content: StackPanel(
    children: [
      RadioButton<String>(value: 'day', text: 'Day'),
      RadioButton<String>(value: 'night', text: 'Night'),
    ],
  ),
);
```

`Button` holds `background`, `cornerRadius`, `borderColor`, `borderWidth` and
`ellipsize`, and it calls `onClick` on the click and on the Space and Enter keys.
`borderBottomColor` is the color of the lower edge of the outline: it is empty by
default, so the outline keeps one color all the way around until a theme gives
the lower edge a darker one. `minHeight` is the height the button never drops
below — a theme that holds a scale gives the button the height of its own style
here, and the content then stands in the middle of the button.
The variant of a button says how the theme paints its body: `variant` is
`ButtonVariant.solid` (the default), `ButtonVariant.outline` or
`ButtonVariant.minimal`. The variant is a class of CSS, so the theme decides
how it looks. A button of the minimal variant is a sign and not a plate: the
theme of Tactile gives it no fill, no line and no shadow, and it takes a soft
fill under the pointer. The body of a button is painted by the look of the
theme, and a look may hold a gradient — a button that keeps no fill keeps no
gradient either, so the toolkit takes the gradient away from the look of every
variant that is not solid. A button with `isDefault` is the default button of its window:
it pulses the way the
default button of Mac OS X pulses, and the Return key takes it even when the
focus stands somewhere else. The color of the default button is
`defaultButtonBackground`, the time of the pulse is `pulseDuration` and the
share of the white that the pulse adds is `pulseStrength` — a theme that takes
the pulse away sets it to zero. A theme may also give the default button a look
of its own with `defaultButtonLook`, an outline of its own with
`defaultButtonBorderColor` and a lower edge of its own with
`defaultButtonBorderBottomColor`. The default button of the solid variant that can
be used also holds the class of CSS `default-button`, so a rule of the theme
reaches the text and the icon inside it. Every element that cannot be used
holds the class `is-disabled`, so a theme mutes the text and the icon of a
control that is out of use.
The switches share the properties of the base: `isChecked`, `text`, `fontSize`,
`color` and `onChanged`. `CheckBox` adds the shape of its box:
`boxFillColor`, `boxBorderColor`, `checkMarkColor`, `boxRadius` and
`boxBorderWidth`. `RadioButton` holds `circleFillColor`, `circleColor` and
`dotColor`: the circle of the button is filled, ringed and, when the button is
checked, dotted.

`RadioGroup` holds `selectedValue` and `orientation`, and it tells about the
change of the choice with `addChangedHandler`. The group is a focus scope: the
arrows walk through its buttons.

## Numbers

| Widget | What it is |
|---|---|
| `Slider` | A thumb that picks a number from a range. |
| `ProgressBar` | A bar that shows how much of a task is done. |

```dart
Slider(minimum: 0, maximum: 100, value: 40, step: 5, onChanged: (value) {});

ProgressBar(value: 0.4);
ProgressBar(isIndeterminate: true);
```

`Slider` holds `minimum`, `maximum`, `value`, `step` and `orientation`, and
the pointer, the arrows and the Page keys move it. The line around its thumb is
`thumbBorderColor` with the width of `thumbBorderWidth`; both are empty by
default, and a theme gives them to a white thumb that stands on a white card.
`ProgressBar` holds
`value`, `isIndeterminate` and `orientation`; the indefinite bar animates
itself.

## The document

| Widget | What it is |
|---|---|
| `TextView` | The control that shows a document and lets a person write it. |

```dart
final document = Document(buffer: TextBuffer(text: 'Hello'));
final view = TextView(document: document);
```

`TextView` holds `document`, `fontSize`, `fontFamily`, `color`, `background`,
`selectionColor`, `caretColor` and `readOnly`, and the commands of the clipboard
`copySelection`, `cutSelection` and `paste`. The control lays out the lines of
the text that are seen only and gives the other lines the estimated height, so
a document of many megabytes opens at once. The document scrolls inside the
control: `verticalScrollBar` is the bar that the control shows when the text
does not fit, the thumb of the bar is dragged with the pointer, a click on the
track scrolls by one page, and the press on the bar leaves the caret and the
selection of the text alone. The room of `padding` keeps the text of the
document away from the edges of the control, and the scroll bar of the control
stands at the edge of the control itself. The document holds the text, the
named styles, the named anchors, the blocks and the objects inside the text;
[editor.md](editor.md) describes the model of a document, the file of a
document and the import and the export of the formats of the world.

```dart
final view = TextView(
  fontSize: 14,
  fontFamily: 'Consolas',
  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
);
```

The formats of the world live next to the control: `DocumentFormat` for the
file of the toolkit, `MarkdownCodec` for Markdown, `HtmlCodec` for HTML and
`DocxCodec` for the file of Word.

The control holds `syntaxRegistry` — the registry of the highlighters of the
program. The control asks the registry for the highlighter of the language of
a block of code, and the highlight lies under the markup of the document. The
highlight is a derived layer: it never reaches the file of the document and
never goes to the stack of the undo.

The objects of the document stand in the text as boxes. The program draws
them with `embedPainter` or gives them a widget of its own with
`embedBuilder`, and the control puts an object into the text with
`insertEmbed` and takes it out with `removeEmbed`. The size of the box comes
from the attributes `width` and `height` of the object.

The commands of the writing are `toggleBold`, `toggleItalic`,
`toggleUnderline`, `toggleStrikethrough`, `toggleCode`, `setHeadingLevel`,
`toggleQuote`, `toggleBulletList`, `toggleOrderedList` and `removeMarkup`. The
state of the commands is `isBold`, `isItalic`, `isUnderlined`,
`isStrikethrough`, `isCode`, `isQuote`, `isBulletList`, `isOrderedList` and
`headingLevel`, so a panel of the program may show which of them are on. The
keys do the same: `Ctrl+B` is bold, `Ctrl+I` is slanted, `Ctrl+U` is
underlined, `Ctrl+E` is monospaced, `Ctrl+Shift+X` is struck through,
`Ctrl+Alt+1` to `Ctrl+Alt+6` are the headings, `Ctrl+Shift+7` is the numbered
list and `Ctrl+Shift+8` is the list of dots.

## Text input

| Widget | What it is |
|---|---|
| `TextBox` | A field with one line of text. |
| `TextArea` | A field with many lines of text. |
| `PasswordBox` | A field that hides its text. |

```dart
TextBox(text: '', fontSize: 14, background: Colors.white);

TextArea(text: '', fontSize: 14);

PasswordBox();
```

Both hold the same properties: `text`, `fontSize`, `fontFamily`, `color`,
`background`, `selectionColor`, `caretColor`, `compositionColor`,
`compositionUnderlineColor`, `cornerRadius`, `borderColor` and `borderWidth`.
They keep the caret, the selection and the composition of the input method,
and they copy and paste through the clipboard of the window. `TextArea` wraps
the text and scrolls it: `verticalScrollBar` is the bar it shows when the text
does not fit, the thumb of the bar is dragged with the pointer, a click on the
track scrolls by one page, and the press on the bar leaves the caret and the
selection of the text alone.

The field holds a document, and the document holds the look of the pieces of
the text. The program makes the chosen text bold, slanted, underlined or
struck through, and the field asks whether the style stands at the chosen
text:

```dart
final editor = TextArea();
editor.selection = const TextSelection(baseOffset: 0, extentOffset: 3);
editor.toggleBold();
print(editor.isBoldActive); // true
```

The styles are the tags of the document (`strong`, `emphasis`, `underline`
and `strike`), so they do not hide each other: a piece of text may be bold
and slanted at the same time. A caret takes the style for the text that comes
after it, and the change of the style is taken back with Ctrl+Z together with
the changes of the text. The keys Ctrl+B, Ctrl+I, Ctrl+U and Ctrl+Shift+X
change the styles.

The field tells the program about the change of the styles, so a program that
shows them may show them again:

```dart
editor.addPropertyListener((event) {
  if (event.property == TextEditor.stylesProperty) updateThePanelOfStyles();
});
```

The file of the disk keeps the plain text: the styles live in the document of
the field and nowhere else.

The family of the font of the text is `fontFamily`: the system takes the font
of the family, and it falls back to the font of its own when it has no font of
that family. The stylesheet says the same with the property `font-family` of
the type `text-box`.

A field that scrolls does not ask for the room of the whole text: it takes
the room it has and the least room it may have when it has none, and the
height of the text stays in the extent of the scroll. A panel that measures
its children without a height therefore does not push the text out of the
window.

`PasswordBox` is a `TextBox` that shows a mask instead of the characters: the
`mask` property holds the character of the mask, and a null mask shows the text
as it is. The mask stands where the characters stand, so the caret and the
selection keep their places, and the text of the field never reaches the tree
of the semantics, so it does not reach a screen reader either.

## Pictures

| Widget | What it is |
|---|---|
| `Image` | A picture from a file, from the memory or from a vector. |
| `Icon` | A named icon of the theme of the icons, or a small picture. |

```dart
Image(source: FileImageSource('assets/owl.png'), fit: ImageFit.contain);

Image(source: SvgImageSource('<svg .../>'));

Icon(iconName: 'plus', size: 16);

Icon(source: FileImageSource('assets/owl.png'), size: 16);
```

The source of a picture is one of `DecodedImageSource`, `PngImageSource`,
`FileImageSource` and `SvgImageSource`. `Image` holds `source`, `fit`,
`opacity` and `name`. `Icon` holds `size` instead of `fit`, and it holds the
name of the icon, its weight and its color.

## The icons

| Widget | What it is |
|---|---|
| `IconTheme` | The theme of the named icons of a window or of a program. |
| `IconData` | The picture of one icon in one or more weights. |
| `IconWeight` | The weight of an icon: thin, light, regular, bold, fill, duotone. |

```dart
import 'package:duix/dui.dart';
import 'package:duix/icons.dart';

final window = Window(content: Button(icon: 'plus'));
window.iconTheme.addAll(phosphorIcons);
```

A picture and an icon are two different things, the way they are two different
things in GTK. `Image` shows a picture that the program has: a file, a picture
in the memory or the markup of a vector. `Icon` shows an icon of a theme by its
name, and the theme of the window gives the picture of it.

The theme of the window is looked at first and the theme of the program then,
so the icons of one window can differ from the icons of the others. The theme
tells about its changes, so the icons of the window are drawn again when the
set of them changes.

The icon takes the color of the control that holds it, so a theme paints the
icons of its controls the way it paints their text. A stylesheet paints the
icons with the type `icon`, and a rule that names an ancestor paints the icon
of a button by the intent of the button:

```css
icon {
  color: #f6f7f9;
}

button.intent-primary icon {
  color: #ffffff;
}
```

The weight of the icon tells which picture of the theme to take: a set of icons
can hold the same icon in several weights, and the usual weight answers for the
weights that the set does not have.

The set of Phosphor comes with the toolkit: it holds more than a thousand
icons in the weight of `regular`, and the license of the set is MIT. The other
weights of the set are not bundled — the theme holds them, and the script
`tool/generate_icons.py` builds a file of them from the SVG files of the set.

A button can show an icon instead of its text: the icon stands in the middle of
the button, and the text of the program waits for the icon. The size of the
icon is the property `iconSize` of the button. The color of the icon is the
property `iconColor`, and it is empty by default: then the icon takes the
color of the theme, like the text of the button takes it. A program that wants
its own color sets it, and the color of the program is stronger than the color
of the theme.

```dart
Button(icon: 'trash');

Button(
  content: Box(
    orientation: Orientation.horizontal,
    spacing: 8,
    children: [Icon(iconName: 'plus'), Label(text: 'Add')],
  ),
);
```

## The tabs

| Widget | What it is |
|---|---|
| `TabView` | The pages of a program: it holds them and shows one of them. |
| `TabBar` | The strip of the buttons of the pages of a view. |
| `TabButton` | The button of one page in the bar. |
| `TabPage` | One page of a view: its content and the data of its header. |
| `TabOverview` | The page that shows all the pages of a view at once. |
| `TabControl` | The pages of a notebook under their headers. |
| `Tab` | One page of a notebook: its content and the data of its header. |

The set of the tabs answers to the design of Adwaita: the view holds the pages
of a program and shows one of them, the bar shows the button of every page and
keeps them in step with the view, and the overview is a page that shows all the
pages at once.

```dart
final view = TabView(
  pages: [
    TabPage(
      title: 'Home',
      icon: 'house',
      content: Label(text: 'The first page'),
    ),
    TabPage(
      title: 'Files',
      icon: 'folder',
      isClosable: true,
      content: Label(text: 'The second page'),
    ),
  ],
);

final bar = TabBar(view: view);
```

The view holds the pages and shows the content of the chosen one. It fills its
container: it asks for the free space along both axes, the way a tab view of
Adwaita does, and the page stretches with its content to the whole room of the
view — a text view inside a page gets the height of the tab and scrolls inside
it. A click on the button of a page in the bar chooses it, and the keyboard
moves the choice with the arrows and with the page up and the page down keys,
the way a notebook of GTK moves it. The program hears about the change of the
choice:

```dart
view.addChangedListener((view, oldPage, newPage) {
  print('The chosen page is "${newPage?.title}".');
});
```

A page that may be closed has a cross at the end of its button, and a click on
the cross closes the page. The program is asked first, so a page that holds
changes may stay:

```dart
view.onClosePage = (page) async {
  final answer = await askAboutTheChanges(page);
  return answer == Answer.discard;
};
```

The cross has a look of its own: `closeSize` is the side of the cross,
`closeStrokeWidth` the width of its line, `closeGap` the room between the title
of the page and the cross (`gap` while neither the program nor the theme names
one), and `closeHoverSize` with `closeHoverColor` a round plate that stands
behind the cross while the pointer is over the cross itself.

A button may have a width of its own: `maxTabWidth` is the widest it becomes,
`minTabWidth` the narrowest a button of a page that rests becomes, and
`selectedMinTabWidth` the narrowest the chosen page becomes. A title that does
not fit is cut with an ellipsis that ends `ellipsisGap` (8 pixels) before the
cross, so the cross keeps its place at the end of the button, and `isTruncated`
tells whether the title was cut. A button whose title was cut shows the whole
title in a hint after `defaultTooltipDelay` (400 milliseconds) of the pointer
resting on it; a button whose title fits shows no hint:

```dart
final button = bar.buttons.first
  ..maxTabWidth = 200
  ..minTabWidth = 60
  ..selectedMinTabWidth = 96;
```

The bar takes the button of every page of the view and follows the choice of
the view, so the program does not build the strip of buttons itself. A page
that comes to the view gets a button, and a page that leaves takes its button
with it. The bar draws the line under the strip of the buttons, and the chosen
page has the line of the accent under it — the look of the tabs of Blueprint.

The strip is the chrome of a window, so the bar takes a fill of its own
(`background`), a height it never drops below (`themeMinHeight`) and a part that
stands after the buttons (`trailing`) — the button that opens a new page stands
there, next to the last tab and as high as the strip:

```dart
final bar = TabBar(view: view)
  ..background = const Color(0xFFF3F4F6)
  ..themeMinHeight = 34
  ..trailing = Button(content: Label(text: '+'), onClick: openNewPage);
```

The bar has two zones: the strip of the buttons, which scrolls, and the part
after it, which never leaves the bar. While the buttons fit, the part stands
right after the last button; when the strip comes to the end of the bar, the
part stops at the end of the bar with `trailingGap` (8 pixels by default) of
room before it, and the strip scrolls inside the room that is left.

The vertical wheel of the mouse over the bar scrolls the strip sideways, the
way a desktop program does. When the choice of the view changes, the strip
scrolls so that the chosen button is whole in sight, with `ensureVisibleMargin`
(16 pixels) of room at the edge; `scrollDuration` (180 milliseconds) sets how
long the scroll takes, and `Duration.zero` makes it jump. An edge of the strip
that cuts a button takes a `fadeWidth` (16 pixels) gradient of `fadeColor` —
the `background` of the bar by default — from clear to opaque, so the cut reads
as a cut and not as an end:

```dart
final bar = TabBar(view: view)
  ..trailingGap = 8
  ..fadeWidth = 16
  ..ensureVisibleMargin = 16
  ..scrollDuration = const Duration(milliseconds: 180);
```

A tab may be attached to the surface it opens, the way the tabs of Chrome and
of the Notepad of Windows 11 are: `cornerRadius` rounds the upper corners,
`bottomCornerRadius` keeps the lower ones square, `selectedFill` gives the
chosen tab the color of the canvas, and `borderColor` with `borderWidth` draws
the line around it — a line that has no lower edge while the lower corners stay
square, so the chosen tab and the canvas read as one piece of the window. A tab
that stands free in the strip takes a `bottomCornerRadius` of its own, and a tab
with `underlineWidth` of zero has no line of the accent under it.

The overview is a page of the view: when it is chosen, the view shows the
button of every page, and a click on one of them chooses that page.

```dart
final overview = TabOverview();
final view = TabView(pages: [first, second, overview]);
```

The theme paints the buttons of the pages through their properties:
`labelColor` and `selectedLabelColor` are the colors of the titles,
`hoverColor` is the fill under the pointer, `closeColor` is the color of the
cross, and `underlineColor` is the color of the line under the chosen page. The
line under the whole strip is the `dividerColor` of the bar. A table of styles
of CSS paints them the same way:

```css
tab-button {
  label-color: #5c7080;
  selected-label-color: #1c2127;
  underline-color: #2d72d2;
}

tab-bar {
  divider-color: rgba(17, 20, 24, 0.15);
}
```

### The notebook

The `TabControl` is the older set of the tabs: it holds the pages of a notebook
and draws the headers of all of them itself.

```dart
final tabs = TabControl(
  tabs: [
    Tab(
      title: 'Overview',
      icon: 'house',
      content: Label(text: 'The first page'),
    ),
    Tab(
      title: 'Files',
      icon: 'folder',
      content: Label(text: 'The second page'),
    ),
  ],
);
```

The control holds the pages of a notebook: every page has a header, and the
control shows the content of the chosen page under the headers of all of them.
A click on a header chooses its page, and the keyboard moves the choice with
the arrows and with the page up and the page down keys, the way a notebook of
GTK moves it.

The headers are drawn by the control itself, so a page holds the data of its
header: the title and the icon. The icon is the name of an icon of the theme of
the icons, so the header shows the icon of the set of the program.

The control is the place of the headers, so the headers can stand at the top of
the control, at its bottom or at its side: `tabPosition` is `TabPosition.top`,
`TabPosition.bottom`, `TabPosition.left` or `TabPosition.right`.

The control draws the headers itself, so it does not close a page and does not
open a new one. A program that needs a cross on the header and a button of a
new page takes the set of the tabs above.

The theme paints the headers through the properties of the control:
`labelColor` and `selectedLabelColor` are the colors of the titles, and
`underlineColor` is the color of the line under the chosen header. A table of
styles of CSS paints them the same way:

```css
tab-control {
  label-color: #f6f7f9;
  underline-color: #8abbff;
}
```

## The line through the text

The span of a text knows the bold, the slant, the underline and the line
through the text, so a piece of text may have all of them at once:

```dart
const TextSpan(
  text: 'The text',
  bold: true,
  italic: true,
  underline: true,
  strikethrough: true,
);
```

## The table

| Widget | What it is |
|---|---|
| `DataGrid<T>` | A table of rows and columns, with a sort and a choice. |
| `DataGridColumn<T>` | One column of a table: its header, its cells and its width. |

```dart
final grid = DataGrid<File>(
  model: files,
  columns: [
    DataGridColumn<File>(
      title: 'Name',
      value: (file) => file.name,
      sortKey: (file) => file.name,
      width: 220,
    ),
    DataGridColumn<File>(
      title: 'Size',
      value: (file) => '${file.size} B',
      sortKey: (file) => file.size,
      width: 140,
    ),
  ],
);
```

The table is a list with many columns, the way a table of GTK and a table of
Blueprint are. The rows come from the chain of the models, the same as the
chain of a list: the model holds the rows, the filter model holds the rows
that pass the filter, and the model of the choice holds the chosen rows.

The columns are given by the program: a column holds the title of its header,
the text of its cells and the width it takes. A column with a `sortKey` or with
a `comparator` of its own can be sorted, and a click on its header stands the
rows in the order of that column. The next click on the same header turns the
order around, and the mark at the right of the title of the column shows the
way of the sort.

The sort does not change the choice: the rows that are chosen stay chosen when
the table is sorted, because the sort is only the order the rows stand in.

A click on a row chooses it, the keyboard moves the choice with the arrows and
with the home and the end keys, and Space and Enter choose the chosen row. The
table tells about the rows the same way a list does: a row is clicked,
double-clicked or chosen.

The table chooses many rows at once, the way a table of GTK does: `Shift` with
the arrows extends the choice, and `Ctrl+A` chooses every row. A plain click
chooses one row and drops the others.

The mouse chooses many rows too: `Ctrl` with a click adds the row to the
choice or takes it away, and `Shift` with a click extends the choice from the
row that was chosen last. The events of the pointer carry the state of the
keys, so the table tells these clicks from plain ones.

Every second row can take a stripe, the way a table of Blueprint has them:
`alternatingRowColor` is the color of the background of the odd rows, and it
is empty by default.

The user changes the width of a column by dragging the border between the
columns in the strip of the headers: the pointer over the border takes the
shape of the change of the width, and the column beside the border takes the
new width. The program sets the width itself with `setColumnWidth` and reads
it with `columnWidth`, and a table that does not want the borders says so with
`canResizeColumns`.

The table scrolls inside its own area: the strip of the headers stays where it
is, and the rows go under it. The wheel scrolls the rows, a scroll bar stands
at the right of the rows while the table has more rows than it can show, and
`Page Up` and `Page Down` move the choice by a page. The scroll does not
change the order of the rows and does not take the choice away: the chosen row
stays chosen and stays in the visible part of the table.

The table scrolls to the sides as well: the columns stand one after another,
and a column that does not fit the area of the table goes under the next one.
The wheel scrolls the columns, a scroll bar stands under the rows while the
columns are wider than the area of the table, and the titles of the columns
scroll with them. The scroll to the sides does not change the order of the
rows and does not take the choice away either.

The area of the table is the area that the parent gives to it, so the program
bounds it: the window gives the whole height to its content, and `maxHeight`
of the table keeps it from growing above the height that the program wants.

```dart
final grid = DataGrid<File>(model: files, columns: columns)
  ..maxHeight = 280;
```

The scroll of the table is a property, so a program can move it itself:
`verticalOffset` is the place of the first row, `horizontalOffset` is the
place of the first column, `scrollTo` and `scrollBy` move the rows and the
columns, and `maxVerticalOffset` and `maxHorizontalOffset` are the ends of
the scroll.

```dart
grid.scrollTo(vertical: 120, horizontal: 60);
```

The theme paints the table through the properties of the control:
`labelColor` and `headerLabelColor` are the colors of the texts,
`selectionColor` and `hoverColor` are the colors of the backgrounds of the
chosen row and of the row under the pointer, and `dividerColor` is the color
of the lines between the rows. A table of styles of CSS paints them the same
way:

```css
data-grid {
  label-color: #f6f7f9;
  header-background-color: rgba(255, 255, 255, 0.06);
  sort-indicator-color: #8abbff;
}
```

The cells of the table hold a text, and a column can hold a widget of its own
instead: the builder of the column takes the row and returns the element that
stands in the cell. The table builds the element for the rows that stand in
the visible part of the table and releases it when the row goes away, so a
column with a widget does not cost a widget for every row of the table.

```dart
DataGridColumn<File>(
  title: 'Kind',
  value: (file) => file.kind,
  sortKey: (file) => file.kind,
  width: 120,
  cellBuilder: (file) => Icon(iconName: 'file'),
);
```

The value of a column with a builder is still needed for the sort of the
column, and the widget of the cell takes the row of the cell as its data.

The secondary button of the pointer opens the menu of the row under it: the
builder of the table takes the table, the row and the number of the row, and
returns the menu that opens at the place of the pointer. The row under the
pointer is chosen first, the way a table of GTK does it, and a table without a
builder ignores the secondary button.

```dart
grid.contextMenuBuilder = (grid, item, row) => Menu(
  items: [
    MenuItem(text: 'Open', onClick: (entry) => open(item)),
    MenuItem(text: 'Delete', onClick: (entry) => remove(item)),
  ],
);
```

## Lists and the choice

| Widget | What it is |
|---|---|
| `ListView<T>` | A list of items with a choice. |
| `ListBox<T>` | The same list in a frame. |
| `ComboBox<T>` | A field that opens a list of the items. |
| `TreeView<T>` | A tree of the nodes, with a choice. |
| `Menu` / `MenuItem` | A list of the points of a choice. |
| `PopupMenu` | A menu that opens in the popup layer of the window. |
| `ContextMenu` | A menu that belongs to an element. |

```dart
final list = ListView<String>(
  model: model,
  filterModel: filter,
  onItemActivated: (item) => open(item),
  itemTemplate: (item) => Label(text: item),
);

final tree = TreeView<String>(
  nodes: [root],
  nodeTemplate: (node) => Label(text: node.value),
  onItemExpanded: (node) => print('opened ${node.value}'),
);

final menu = Menu(items: [
  MenuItem(text: 'Open', hotkey: 'Ctrl+O', onClick: (item) {}),
  MenuItem(text: 'Autosave', isCheckable: true, isChecked: true),
  MenuItem(isSeparator: true),
  MenuItem(text: 'Quit', onClick: (item) => quit()),
]);
```

The list keeps the chain of models — the model of the items, the model of the
filter and the model of the choice. The list takes the focus, the arrows move
the choice, Space and Enter choose the chosen item, and a double click
chooses the item under the pointer.

The pointer of the list and of the tree belongs to them: the press chooses the
row under the pointer, the release tells the click, and the row under the
pointer stands out with the color of `hoverColor`. The click comes on the
release, the way GTK tells it. The marker of the tree opens the node on the
press and does not choose it.

The tree shows the visible nodes of the tree. A node with children stands out
with a marker: the marker and the right arrow open the node, the left arrow
closes it or goes to its parent, the space bar opens and closes it, and Enter
chooses it.

The menu keeps the focus: the arrows and the Home and End keys walk through
the items and skip the separators, and Enter chooses the item that stands
out. `PopupMenu` opens a menu under an element or at the point of the pointer,
and `ContextMenu` belongs to an element and opens on the secondary button of
the pointer.

A menu keeps the column of the mark of the state of its rows while at least one
of its rows shows a mark, so the text of every row stands on one line:
`checkWidth` is the width of that column and `checkGap` is the room between the
mark and the text of the row. A menu without such a row keeps no column, and
the text of its rows stands at `itemPadding` from the edge of the row;
`resolvedCheckWidth` is the column a row really takes, and `keepsCheckColumn`
tells whether the menu keeps one.

The menu takes the widest text and the widest hotkey of its rows, so the room
between them is never less than `hotkeyGap` whatever rows they stand in. The
line of a separator keeps `separatorMargin` above and below itself and
`separatorInset` from the edges of its row, so a theme that keeps the line
inside the menu gives it the room of `itemPadding`.

The plate under the row that stands out takes `highlightRadius` and
`highlightInset`: the plate stands inside the row, so its corners stay
concentric with the corners of the menu. A radius of zero draws the plate as a
plain rectangle that fills the whole row.

The models of the list and the tree:

| Model | What it is |
|---|---|
| `ListModel<T>` | The data of a list and the changes of its items. |
| `FilterModel<T>` | The items of a model that pass a rule. |
| `SelectionModel` | The chosen items of a model. |
| `ObservableCollection<T>` | A list that tells about its changes. |

## Layout

| Widget | What it is |
|---|---|
| `Box` | A panel that puts its children into a row or a column. |
| `StackPanel` | A panel that puts its children one under another. |
| `DockPanel` | A panel that puts its children against its edges. |
| `Grid` | A panel of rows and columns. |
| `ScrollViewer` | An area that scrolls its content. |
| `ScrollBar` | A bar with a thumb. |
| `Border` | A frame around one child. |
| `GroupBox` | A frame around one child with a header. |
| `Separator` | A line between two parts of a layout. |

```dart
Box(
  orientation: Orientation.horizontal,
  spacing: 8,
  homogeneous: true,
  margins: const EdgeInsets.all(12),
  children: [first, second, third],
);

box.append(child);
box.appendAfter(other, first);
box.reorderAfter(child, null);
box.remove(other);

StackPanel(
  orientation: Orientation.vertical,
  spacing: 12,
  padding: const EdgeInsets.all(24),
  children: [header, body],
);

final sidebar = Label(text: 'Menu');
DockPanel.setDock(sidebar, Dock.left);

DockPanel(children: [sidebar, content]);

WrapPanel(
  orientation: Orientation.horizontal,
  spacing: 8,
  lineSpacing: 8,
  children: [chip, card, badge],
);

Canvas(children: [marker, badge]);
Canvas.put(marker, left: 24, top: 24);
Canvas.setWidth(badge, 120);

UniformGrid(columns: 4, spacing: 8, children: tiles);

Grid(
  columns: [ColumnDefinition(width: GridLength.star())],
  rows: [RowDefinition(height: GridLength.pixel(120))],
  children: [content],
);

ScrollViewer(
  content: longContent,
  verticalScrollBarVisibility: ScrollBarVisibility.auto,
);
```

`Box` follows `GtkBox` of GTK 4: `orientation` picks the row or the column,
`spacing` is the space between the children, `homogeneous` gives every child
the same size along the axis, and `margins` — or `marginTop`, `marginBottom`,
`marginLeft` and `marginRight` — keeps the children away from the edges. The
children are added, inserted, moved and removed with `append`, `prepend`,
`appendAfter`, `remove` and `reorderAfter`; a null sibling means the
beginning, and a child that is moved stays mounted and keeps the focus.
`StackPanel` divides the free room between the children that ask for it along
its own axis — with `expandsHorizontally` or `expandsVertically` — and `Box`
does the same. `WrapPanel` follows the `WrapBox` of libadwaita: the children
stand in a row, and a new line starts when the next child does not fit into
the line; the `orientation` picks the rows or the columns, the `spacing` is
the space between the children of one line, and the `lineSpacing` is the space
between the lines. `Canvas` places its children by their own coordinates, the
way the `Fixed` of GTK does: `Canvas.put` sets the point of a child,
`Canvas.setLeft` and `Canvas.setTop` write a side of it, and
`Canvas.setWidth` and `Canvas.setHeight` give the child its size; a child
without a size keeps the size it asks for. A child that stands outside of the
canvas is cut by its edge, the way the children of a container of GTK are. `UniformGrid` divides its room into
equal cells: `columns` and `rows` say how many cells there are, a count of zero
means that the grid counts it from the children, `spacing` keeps the cells
apart, and the children fill the cell they stand in. `DockPanel` puts a child against an
edge with `DockPanel.setDock` and lets the last child take the rest. `Grid`
measures its rows and columns with `GridLength.auto`, `GridLength.pixel` and
`GridLength.star`.

`Border` holds `color`, `padding`, `cornerRadius`, `borderColor` and
`borderWidth`. `GroupBox` holds `header`, `headerFontSize`, `headerColor`,
`borderColor`, `borderWidth`, `cornerRadius` and `padding`. `Separator` holds
`orientation`, `thickness` and `color`.

`ScrollViewer` takes the room it has and the least room it may have when it
has none — 60 by 60 — so a panel that measures its children without a height
does not push the content out of the window. The content scrolls in the room
the viewer gets.

`ScrollBar` holds `minimum`, `maximum`, `value`, `viewportSize`, `thickness`
and `orientation`. A bar with `showsArrows` draws the arrows of Mac OS X: both
of them stand at one end of the bar — at the lower end of a vertical one and at
the right end of a horizontal one — and a click on an arrow scrolls the bar by
one line (`lineStep`).

The thumb of the bar is drawn by the theme: `thumbColor` names its color in
every state of the bar, `thumbRadius` names the radius of its corners and
`thumbThickness` names its width across the scrolling direction, so the thumb
may grow under the pointer. The thumb stands in the middle of the bar, so a
thumb of six pixels keeps three pixels of the bar on both sides of it. The
radius of the corners never exceeds the half of the smaller side of the thumb,
so a radius of a thousand makes the thumb a capsule. The track of the bar is
painted by `trackColor`, and a track of no color is no track at all.

```dart
final bar = ScrollBar()
  ..thumbColor = StateValue(
    normal: const Color(0x38000000),
    hovered: const Color(0x61000000),
  )
  ..thumbRadius = 999
  ..thumbThickness = const StateValue<double>(normal: 6, hovered: 8)
  ..trackColor = StateValue.constant(const Color(0x00000000));
```

## Overlays and toasts

| Widget | What it is |
|---|---|
| `Overlay` | A container that puts its children on top of each other. |
| `Toast` | A short message that stands over the content of a window. |
| `ToastOverlay` | A container that shows the toasts over its content. |

```dart
final overlay = Overlay(child: Image(source: picture));
overlay.addOverlay(
  Label(text: 'New'),
  horizontal: HorizontalAlignment.end,
  vertical: VerticalAlignment.top,
);

final toasts = ToastOverlay(child: content);
toasts.addToast(
  Toast(
    title: 'The file is saved',
    description: 'The name of the file is longer now.',
    buttonLabel: 'Undo',
    onButtonPressed: (toast) => undo(),
  ),
);
```

`Overlay` follows `GtkOverlay` of GTK 4: the first child is the main child and it
takes the whole area, and every other child is an overlay above it. An overlay
keeps the size it asks for and stands where its alignment says; without an
alignment it stands at the start of the area, at its top. The overlay that was
added last stands on top of the others and takes the press under itself.

`Toast` follows `AdwToast` of libadwaita: it holds a title, an optional
description and an optional button with an action, and it is a card — the theme
paints its body, its frame and the shadow under it. The sign at the end of the
card closes the toast. `Toast` holds `title`, `description`, `buttonLabel`,
`timeout`, `priority`, `background`, `borderColor`, `borderWidth`,
`cornerRadius` and `padding`. The time of the toast is five seconds by default,
and a time of zero keeps the toast on the screen until the program takes it
away.

`ToastOverlay` follows `AdwToastOverlay`: it holds the content of the window and
shows the toasts over it in a stack. The newest toast stands at the bottom of
the overlay in the middle, and the older ones stand above it, so a few toasts
are seen at the same time. The stack holds three toasts by default
(`maxVisibleToasts`), and the room between them is `stackGap`. A toast that
comes while the stack is full waits in the queue, and the queue moves on when a
place frees up. A toast with the high priority (`ToastPriority.high`, the
`priority` of the toast) comes at once even then: it takes the place of the
oldest toast of the stack, and that toast waits in the queue. The toast comes up
from the lower edge of the overlay and is taken away by its own time, by the
Escape key — it takes the newest toast of the stack — or by the sign at its end.
The content under the toasts keeps its room: the toasts are measured and
arranged on their own.

## The hints, the cards and the tags

| Widget | What it is |
|---|---|
| `Tooltip` | A hint that comes when the pointer rests on a control. |
| `TooltipCard` | The card of a hint. |
| `Surface` | A round body with a fill and a frame. |
| `Card` | A surface that stands above the content and casts a shadow on it. |
| `Badge` | A small mark with a count in it. |
| `Chip` | A small tag with a sign that takes it away. |

```dart
final save = Button(content: Label(text: 'Save'));
Tooltip(text: 'Saves the file').attachTo(save);

final card = Card(
  content: Label(text: 'The card stands above the content'),
);

final badge = Badge(text: '12');

final chip = Chip(
  text: 'work',
  removable: true,
  onClose: (chip) => remove(chip),
);
```

`Tooltip` follows the hint of GTK: the hint belongs to an element, and it comes
when the pointer rests on the element and stays there for the `delay` (half a
second by default). The pointer that leaves takes the hint away, and the hint
holds a text or a control of the program (`content`). The hint stands in the
layer of the window that holds the shown hints (`Window.tooltipLayer`), so it
covers the content of the window and takes no clicks: the content under the hint
stays alive. The `placement` says where the hint stands, below the element by
default, and above it when there is no room below.

`Surface` paints a round body with a fill (`background`) and a frame
(`borderColor`, `borderWidth`, `cornerRadius`), and it keeps the room around its
content (`padding`). The theme paints the surface, so a program that wants
another look sets the values itself.

The large shapes — the surface and the card, the dialog, the menu, the toast
and the hint — hold a `cornerSmoothing` as well. It says how much of a corner
is a curve of its own: zero keeps the quarter of a circle, and 0.6 gives the
squircle of Figma and of Apple, where the curve of the corner goes on without
a break in its bend. The small controls keep the plain round corner.

`Card` is a surface that stands above the content: it casts a shadow under
itself. The shadow comes with the card, and a theme that paints a shadow of its
own wins.

`Badge` is a small mark with a count in it. It keeps the least size (`minSize`),
so a badge with one sign stands as a circle. The text of a badge stands on the
middle of its capitals, so the space under the letters of the line does not
push the count up.

`Chip` is a small tag. A chip with `removable` shows a sign at its end, and the
press of the sign calls `onClose`.

The theme paints all of them: the names of the types of CSS are `surface`,
`card`, `badge`, `chip` and `tooltip-card`.

## The dialogs and the status bar

| Widget | What it is |
|---|---|
| `Dialog` | A modal dialog over the content of a window. |
| `MessageBox` | A dialog with a question and the buttons of the answer. |
| `StatusBar` | The strip at the bottom of a window that tells the state. |

```dart
final answer = await window.showDialog(
  MessageBox(
    title: 'Save the file?',
    message: 'The file is not saved yet.',
    buttons: const [DialogResult.yes, DialogResult.no],
  ),
);

final status = StatusBar(text: 'Ready');
status.showMessage('The file is saved');
```

`Dialog` is a modal dialog inside the window of the program: it is not a window
of the system. The dialog stands in the middle of the window over the dimmed
content, the content under it does not react to the clicks, and the Escape key
closes it. The dialog holds a title, a body and the buttons of the answer, and
`show()` gives a `Future` of the answer (`DialogResult`).

The dialog keeps the shape of a desktop. The title is the name of the question,
so it is bigger than the text of it and half bold: the size of the font is
`titleFontSize` (16 pixels) and the weight of it is `titleFontWeight` (600).
The title stands over the text that it names, so the room between them is
short: `titleGap` is 8 pixels. The buttons of the answer are a group of their
own, so the room between them and the body of the dialog is `actionsGap` (24
pixels).

The buttons of the answer stand in two groups. The answer of the program stands
at the end of the row of the buttons, and the last button of it stands at the
very end of the row, so the eye finds it last. The buttons that stand apart
from the answer stand at the start of the row, and the room between the groups
is `groupGap` (24 pixels). The way out of a dialog belongs to the second group:

```dart
final dialog = Dialog(title: 'Save the file?');
dialog.buttons.add(saveButton);
dialog.leadingButtons.add(cancelButton);
```

`MessageBox` is the ready-made dialog of a question: it holds the text of the
question and the buttons of the answers, and every button closes the dialog with
its own result. The box keeps the order of a desktop by itself:

- the answer `cancel` stands apart from the answers, at the start of the row;
- the answer `yes` and the answer `ok` are the affirmative ones, so they stand
  at the very end of the row and they are the default button of the dialog —
  the Return key of the keyboard takes them;
- the answer `no` throws the work away, so it holds the class of CSS
  `destructive` and the theme paints its text in the color of the destructive
  actions.

```dart
final answer = await window.showDialog(
  MessageBox(
    title: 'Notepad',
    message: 'Do you want to save the changes to Untitled?',
    buttons: const [DialogResult.yes, DialogResult.no, DialogResult.cancel],
  ),
);
```

The dialog stands in the layer of the window that holds the open dialog
(`Window.dialogLayer`), and it is a separate layer from the popup of the window
(`Window.overlay`) and from the layer of the hints (`Window.tooltipLayer`),
because the three of them behave differently: the popup closes itself when a
click falls outside of it, the hint takes no clicks at all, and the dialog takes
the clicks that fall outside of it and gives them to nobody.

The veil over the content of the window is the black at a quarter of its
strength (`DialogLayer.defaultDimColor`), and it covers the whole window: the
bar of the title of the window stands under it as well. The buttons of the
window are the exception: a user has to be able to close the window that holds
the dialog, so they take the clicks that the dialog does not. An element that
has to stay alive under a modal dialog answers `true` to
`UIElement.isLiveUnderModal`.

### The dialog and the sheet

A dialog changes its shape with the window it stands in, the way the dialog of
Adwaita does it. While the window has room for the dialog, it stands in the
middle of the window as a card. When the window is too narrow or too low for
it, the dialog becomes a **sheet** at the bottom of the window.

The layer of the window (`DialogLayer`) decides the shape by two rules:

- the window is narrower than the width of the card plus
  `DialogLayer.dialogMargin` (32 pixels) — the dialog needs room on both sides
  of it;
- the window is lower than the height of the card plus
  `DialogLayer.dialogVerticalMargin` (64 pixels) — the dialog needs room above
  and below it.

The card is the shape that needs the most room, so the size of the card is the
size that the window has to have. The width of the card is the width of its
text, and it never falls below `minWidth` (320 pixels) and never rises above
`maxWidth` (440 pixels). So the threshold of the width is 352 pixels for a short
question and 472 pixels for a long one.

The layer decides the shape again on every measure, so the dialog follows the
window: a window that becomes small holds the dialog as a sheet, and a window
that grows holds it as a card. The size of the card does not depend on the
shape the dialog has right now, so the decision does not change from one
measure to the next.

A sheet stands at the bottom of the window and takes the whole width of it:

- only its upper corners are round (`sheetCornerRadius`, 16 pixels), and the
  lower ones follow the edge of the window;
- a handle stands in the middle of the upper edge: a capsule of 36 × 4 pixels
  in the color `handleColor`, so the user sees that the sheet can be dragged
  away;
- the shadow under it falls up (`offsetY` −6, blur 24), because the light of
  the window comes from above, and a light line runs along the upper edge;
- its buttons stand in a stack, and every button of the stack takes the whole
  width of the sheet, when the sheet is narrower than
  `stackedButtonsWidth` (360 pixels). A wider sheet keeps its buttons in one
  row.

A program that wants one shape in every window names it:

```dart
final dialog = MessageBox(title: 'Save the file?')
  ..presentation = DialogPresentation.bottomSheet;
```

`DialogPresentation.auto` is the default: the layer of the window decides.
`presentation` is the shape that the program asks for, and `resolvedPresentation`
is the shape that the dialog really has — the layer of the window decides it,
and it changes when the window changes its size.

The handle of a sheet takes the sheet for a drag. A press near the handle
(the place is `sheetGrabPadding`, 10 pixels, wider than the handle itself)
moves the sheet down under the hand of the user. The sheet comes back to its
place when the hand lets it go before the sheet has travelled far enough. A
sheet that has travelled `sheetDismissDistance` (64 pixels) or a quarter of
its height — whichever of the two is the longer — goes out of the window, and
the dialog closes without an answer (`DialogResult.close`). The way back and
the way out take `sheetAnimationDuration` (180 milliseconds).

The layers are not a part of the tree of the content, so they cannot inherit
the theme of that tree: they take the theme of the window, and the theme of the
root of the content when the window has none of its own. A dialog, a popup and
a hint are painted by the theme of the program, so their buttons and their
corners look like the rest of the window.

`StatusBar` is the strip at the bottom of the window. It holds a message and an
icon at its start. The messages stand in a stack: `showMessage` puts a message
on the top of the stack, `popMessage` takes the top one away and shows the one
under it, and `clearMessages` empties the stack.

The part at the end of the bar is `trailing`: a zoom of the program, a count of
the things that wait. The part is measured together with the bar, it stands at
the right end of it, and the message of the bar does not run into it.

```dart
final status = StatusBar(text: 'Ln 1, Col 1')..trailing = Label(text: '100%');
```

The bar is the chrome of a window, so it takes a height it never drops below
(`themeMinHeight`), a hairline along its top (`borderColor` and `borderWidth`,
drawn inside the bar) and a family of the font (`fontFamily`): a monospaced
family gives the digits of the message the same width, so a message that changes
its numbers does not jump. The room at the start and at the end of the bar is
`padding`: a bar that stands at the bottom of a window with round corners needs
the room at both ends, so the last word of the bar never comes close to the
corner of the window.

```dart
final status = StatusBar(text: 'Ln 1, Col 1', fontFamily: 'Consolas')
  ..themeMinHeight = 24
  ..borderColor = const Color(0x14000000)
  ..borderWidth = 1
  ..padding = const EdgeInsets.symmetric(horizontal: 12);
```

## The region that opens

| Widget | What it is |
|---|---|
| `Expander` | A region that opens and closes under a header. |

```dart
final details = Expander(
  title: 'Details',
  child: TextBox(text: 'Something'),
);
```

The header of an expander is a button: a click on it opens the region or
closes it, and the arrow of the header says which of the two it is. The
keyboard does the same — the Enter and the Space keys open the region and
close it. The program may open the region itself (`expand`, `collapse`,
`toggle`) and hears about it (`addExpandedHandler`,
`addCollapsedHandler`).

The region opens and closes with an animation, so it grows and shrinks
instead of appearing at once. The theme paints the expander: the type of
CSS is `expander`, and it gives the color of the title, the color of the
arrow, the height of the header and the size of the font of the title.

## The change of the drawing

| Widget | What it is |
|---|---|
| `Transform` | A shift, a scale and a turn of the drawing. |
| `Matrix` | The matrix of a change: it tells where a point goes and takes it back. |

```dart
label.renderTransform = const Transform(scaleX: 1.5, rotation: 0.2);
```

The property `renderTransform` of an element changes the drawing of the
element and of its descendants, but not the place they take in the layout:
the layout of the element stays the same, the way the transform of a visual
of WPF does it. The scale and the turn happen around the middle of the
element, and `renderTransformOrigin` names another point of the plane.

The pointer takes the change back: the hit of an element is looked for in
its own coordinates, and the place of a pointer event is the place that the
element sees. So a button under a scale stays a button.

## The split views

| Widget | What it is |
|---|---|
| `Splitter` | A container that divides its room between panes with borders that can be dragged. |
| `NavigationSplitView` | A window with a sidebar and a content area. |
| `OverlaySplitView` | A content area with a panel that stands over it. |

```dart
final panes = Splitter(
  children: [sidebar, content],
);

final split = NavigationSplitView(
  sidebar: sidebar,
  content: content,
);

final overlay = OverlaySplitView(
  content: page,
  overlay: panel,
  overlayWidth: 260,
);
```

`Splitter` divides its room between any number of panes: the panes stand
side by side or one above another (`orientation`), and a border stands
between every two of them. The border can be dragged, so the pane before
it grows and the pane after it shrinks. The panes share the room of the
splitter, so a window that changes its size keeps the proportions of the
panes: the size of a pane is `paneSize` and the program may set it with
`setPaneSize`, and a pane never shrinks below `minPaneSize`. The program
hears about a pane that took another size through
`addPaneResizedHandler`.

`NavigationSplitView` follows `AdwNavigationSplitView` of libadwaita: the
sidebar stands at the start of the window and the content takes the rest of it.
The border between them can be dragged, so the width of the sidebar follows
the pointer. It holds `sidebarWidth` (230), `minSidebarWidth` (180),
`maxSidebarWidth` (320), `minContentWidth` (360) and `breakpoint` (400).

The border between the parts of a split view is a handle of its own. The room
that takes the pointer around it is wider than the line itself: `handleWidth`
(6) is the width of that room, so the pointer takes the border when it rests
within three pixels of the line. The line is `handleColor`, and the pointer
that rests on it turns into the arrow that resizes the parts. The line takes
the color of `handleHoverColor` after the pointer has rested on it for
`handleHoverDelay` (120 milliseconds), so the line does not flash when the
pointer passes it by.

```dart
final split = NavigationSplitView(
  sidebar: sidebar,
  content: content,
)
  ..handleWidth = 6
  ..handleColor = const Color(0x14FFFFFF)
  ..handleHoverColor = const Color(0x99589CF0)
  ..handleHoverDelay = const Duration(milliseconds: 120);
```

A narrow window has no room for two parts: the sidebar steps over the content
and stands above it as a panel, and the content takes the whole width. The
split view collapses itself when the window is narrower than the `breakpoint`,
and a program can collapse it at any time with the `collapsed` property. A
collapsed sidebar is shown with `showSidebar()` and taken away with
`hideSidebar()`; the panel slides in and out. `isCollapsed` tells whether the
sidebar stands over the content right now, and `isSidebarShown` tells whether
it is shown at all.

`OverlaySplitView` follows `AdwOverlaySplitView` of libadwaita: the content
takes the window and the overlay stands at the end of it. When the window is
wide enough for both parts, the content gives the overlay its room and the two
stand side by side. When the window is narrow, the overlay steps over the
content and stands above it, and the content takes the whole width. It holds
`overlayWidth` (320), `minOverlayWidth` (200), `maxOverlayWidth` (480) and
`minContentWidth` (360). `showOverlay()` and `hideOverlay()` move the panel,
and the `collapsed` property puts it over the content at any time.

The sidebar stands at the left edge of the window in a tree with the left to
right direction and at its right edge in a tree with the right to left
direction; the same holds for the panel of the overlay.

A theme paints the parts of a split view with the rules of CSS: the type
`navigation-split-view` gives the background of the sidebar, the color of the
border between the parts, the color of the shadow and its blur, and the type
`overlay-split-view` does the same for the panel.

## The breakpoints

| Widget | What it is |
|---|---|
| `BreakpointView` | A view that changes the state of other widgets when the window crosses a breakpoint. |

```dart
final split = NavigationSplitView(sidebar: sidebar, content: content);

final view = BreakpointView(
  content: split,
  breakpoints: [
    Breakpoint(
      condition: const BreakpointCondition.maxWidth(600),
      setters: [
        BreakpointSetter(split, NavigationSplitView.sidebarWidthProperty, 200),
      ],
    ),
  ],
);
```

`BreakpointView` follows `AdwBreakpointView` of libadwaita: it holds the content
of the window and watches the size of the window. Every breakpoint of the view
has a condition and a list of setters. The condition of a breakpoint is one of
`BreakpointCondition.maxWidth`, `minWidth`, `maxHeight` and `minHeight`: the
condition of the width is met while the width of the window is at most the value
of it, the condition of the height works the same way.

While the condition of a breakpoint is met, every setter of it writes its value
into the property of its target. When the condition is not met any more, the
value that the property had before comes back. A program that changes the
property while the breakpoint is applied loses its change: the value of the
breakpoint comes back.

The value of a setter must have the type of the property: a setter that writes a
word into a property of a fraction is refused right away. A whole number fits
into a property of fractions, so `300` writes `300.0` into it.

`isApplied(breakpoint)` tells whether the breakpoint is applied right now, and
the list of the breakpoints may be replaced at any time: the values of the
properties that no breakpoint writes into any more come back then.

## The commands and the hotkeys

| Widget | What it is |
|---|---|
| `Command` | The action of the program that a control runs. |
| `CallbackCommand` | The same action, built from the callbacks of the program. |
| `Hotkey` | A combination of keys that runs a command. |
| `HotkeyRegistry` | The registry of the hotkeys of a window. |

```dart
final save = CallbackCommand(
  name: 'save',
  canExecute: () => !document.isEmpty,
  onExecute: () => document.save(),
);

final button = Button(content: Label(text: 'Save'), command: save);
final item = MenuItem(text: 'Save', command: save);

final window = Window(content: panel);
window.hotkeys.bind(Hotkey.parse('Ctrl+S'), save);
```

A command has two parts: `canExecute` tells whether the action can run right
now, and `execute` runs it. A button, a row of a menu and a hotkey work with a
command the same way: they run it when it can run, and they keep quiet when it
cannot. A control of a command that cannot run is disabled, and it comes back
to life when the program tells the command that it changed with
`notifyChanged()`.

The command is the action of the control: the handlers of the click of a
button with a command do not run, and the state of a row of a menu with a
command belongs to the program — the command changes it, and the row shows it.

A hotkey names a key and the modifiers that go with it:
`Hotkey.parse('Ctrl+Shift+S')`. The primary modifier is the Control key of
Windows and Linux and the Command key of Mac OS X, so a hotkey of `Ctrl+S`
runs on every system. The registry of the window keeps one command for every
hotkey; a hotkey that is bound twice keeps the command that was bound last, and
the binding tells about the command that it replaced.

The press of the keys goes first to the element that holds the focus, so a
field of the window takes the press of the copy before the hotkey of the window
sees it.

## The palette of the commands

| Widget | What it is |
|---|---|
| `CommandPalette` | An overlay that runs the commands of the program by their names. |
| `CommandPaletteItem` | A command of the palette with its title, its category and its hotkey. |

```dart
final palette = CommandPalette(
  items: [
    CommandPaletteItem(
      title: 'Save the document',
      category: 'File',
      hotkey: Hotkey.parse('Ctrl+S'),
      command: save,
    ),
    CommandPaletteItem(
      title: 'Change the theme',
      category: 'View',
      command: changeTheme,
    ),
  ],
);

final window = Window(content: Overlay(child: page)..addOverlay(palette));
window.hotkeys.bind(
  Hotkey.parse('Ctrl+K'),
  CallbackCommand(name: 'palette', onExecute: () => palette.open()),
);
```

`CommandPalette` stands over the content of the window: the room around it is
dimmed with `scrimColor`, and the card of the palette stands in the middle of
it. The palette is closed at the start, and `open()`, `close()` and `isOpen`
tell it what to do; a press outside of the card closes it, and the Escape key
closes it too.

The field at the top of the card takes the name of a command. The palette keeps
the items whose title matches the name of the field: the letters of the name
have to stand in the title in the same order, so `save` finds "Save the
document". The item that stands first is chosen, the arrow keys move the
choice down and up, and the Return key runs the command of the chosen item.
`setItems()` puts another list of commands into the palette.

The card of the palette is `width` (560) wide and takes at most
`maxListHeight` (320) of the height of the list of the commands, and it stands
`topMargin` (72) below the top edge of the window.

## The menu bar of the program

| Widget | What it is |
|---|---|
| `MenuBar` | The strip of the titles of the menus of the program. |
| `MenuBarItem` | A title of the bar with the menu that it opens. |

```dart
final bar = MenuBar(
  items: [
    MenuBarItem(
      text: 'File',
      hotkey: Hotkey.parse('Alt+F'),
      menu: Menu(
        items: [
          MenuItem(text: 'Open', command: open),
          MenuItem(text: 'Save', command: save),
        ],
      ),
    ),
  ],
);
```

A press on a title opens its menu under the title, in the popup layer of the
window. Only one menu of the bar stands open at a time: a press on another
title opens that menu and closes the one that stood open. The menu closes when
a row of it is chosen, when the pointer clicks outside of it or when the Escape
key closes the popup.

A title can hold a hotkey of its own — `Alt+F` opens the menu of the title
"File". The hotkey of a title belongs to the window of the bar, so the title
binds it in the registry of the hotkeys of the window while it lives in it.

A title that stands out — the menu of it is open or the pointer is over it —
shows a plate. The plate is a rectangle by default, and
`highlightCornerRadius` makes it a rounded one. The room around the plate is
`highlightInset`, and it is measured from the edges of the strip that holds
the bar of the menus, so the plate of a title keeps its place in the strip
whatever the height of the title is. The menu of a title opens under that
strip, and `popupGap` keeps the room between the plate and the menu, so the
two shapes do not touch each other.

```dart
final view = MenuBarItem(text: 'View')
  ..highlightCornerRadius = 6
  ..highlightInset = const EdgeInsets.symmetric(vertical: 4)
  ..popupGap = 4;
```

The commands of the rows belong to the program, so they are bound in the
registry of the hotkeys of the application: the hotkeys work in every window of
the program, and the rows show the hotkeys that really run their commands. The
window looks at its own registry first, so the hotkey of a window wins over the
hotkey of the program.

```dart
final application = Application(host: host);
application.hotkeys.bind(Hotkey.parse('Ctrl+S'), save);
await application.run(window);
```

## The title bar of the window

| Widget | What it is |
|---|---|
| `HeaderBar` | The strip at the top of a window that holds the title of it and the buttons of the window. |
| `WindowControlsPlacement` | The side of the bar the buttons of the window stand on. |

```dart
final bar = HeaderBar(
  start: [menuLabel, searchField],
  center: Label(text: 'Notes'),
  end: [Button(content: Label(text: 'Save'))],
);
```

The bar holds three slots: `start` at the left edge of it, `end` at the right
edge of it and `center` in the middle. The widget of the middle stands in the
middle of the window and not in the middle of the room that is left between the
two other slots, so the title of the window does not move when the menus at the
start of the bar grow. When the room between the slots is too small for the
widget of the middle, it takes the room that is left and cuts its text.

The slots never stand on each other. The slot at the end of the bar keeps the
room it needs at the edge of the bar, and the slot at the start takes the room
that is left of it: a bar that is too narrow for both cuts the widgets of the
start of it, so a menu bar gives way to the tools of the window instead of
standing over them.

The slots are read and written: a program may put another widget into a slot
of the bar at any time. A widget that moves from one bar to another leaves the
first bar with it, so a program may move a button of the sidebar into the bar
over the content:

```dart
sidebarBar.start = [searchField];
contentBar.start = [menuButton, title];
```

The bar draws the buttons of the window itself when the window has no frame of
the system. macOS keeps three round lights at the left of the bar, and the rest
of the systems keep three flat buttons at the right of it. The side follows the
system the program runs on — `window.platform` — and `controlsPlacement` names
the side itself: `auto`, `left`, `right` or `none`. The flat buttons take the
whole height of the bar and stand at its edge, so they touch the frame of the
window without a room around them, and a room of `controlsGap` keeps them away
from the widgets of the end of the bar. A press of a button of the window calls
`window.minimize()`, `window.maximize()`, `window.restore()` or
`window.close()`.

The bar keeps a hairline under itself: the line takes the last row of the bar
and runs from its left edge to its right edge, so it tells the bar from the
strip of the tabs under it. The thickness of the line is `bottomBorderWidth` and
its color is `bottomBorderColor`, and `showBottomBorder` turns the line off. A
menu that opens over the bar hides the part of the line under it.

A thin line may tell the widgets of the end of the bar from the buttons of the
window, so the two groups of buttons do not read as one row: the line stands
`controlsDividerOffset` pixels away from the last widget of the bar, it is
`controlsDividerHeight` pixels long and it is as thick as a hairline. The color
of the line is `controlsDividerColor`, and a line of no color is no line at all.

```dart
final bar = HeaderBar(
  end: [Button(content: Label(text: 'Save'))],
)
  ..bottomBorderColor = const Color(0x14000000)
  ..bottomBorderWidth = 1
  ..controlsDividerColor = const Color(0x14000000)
  ..controlsDividerOffset = 6
  ..controlsDividerHeight = 14;
```

The bar tells the window which parts of itself the pointer takes the window
with: the empty room between the widgets of the bar is a region of the drag, so
a person drags the window by the bar and not by a button of it. The regions
stand in `window.dragRegions`, and the native layer hands them to the system.

A window without the frame of the system draws its own title bar, so the frame
comes off and the border that resizes the window takes its place:

```dart
final window = Window(
  title: 'Notes',
  content: HeaderBar(center: Label(text: 'Notes'), end: [saveButton]),
)
  ..hasSystemFrame = false
  ..resizeBorder = 6;
```

The look of the bar comes from the theme: `height` (36), `horizontalPadding`
(10), `itemSpacing` (6), `sectionGap` (12), `controlHeight` (28),
`background`, `bottomBorderColor` and `showBottomBorder`. The buttons of the
window have a look of their own: `controlsHeight` (36), `controlsButtonWidth`
(46), `controlsGap` (8), `controlsIconSize` (10), `controlsIconWidth` (1.2),
`controlsIconColor`, `controlsHoverFill`, `controlsPressedFill`,
`controlsCloseHoverFill`, `controlsClosePressedFill` and
`controlsCloseIconColor`.

## The shape of the pointer

| Widget | What it is |
|---|---|
| `Cursor` | The shape of the pointer of the mouse. |

```dart
final field = TextBox(text: 'Text')..cursor = Cursor.text;
final link = Hyperlink(text: 'Link')..cursor = Cursor.pointer;
```

The shape is the property `cursor` of an element, and the value is inherited:
a child without a value of its own follows the parent, so the I-beam of a field
of text reaches the parts of the field, and the hand of a link reaches the text
of the link.

The window follows the element under the pointer, so the shape changes when the
pointer comes over another element, and the element under the pointer that
takes another shape changes it right away. The window tells the shape right now
— `window.cursor` — so a program can show it or react to it.

The field of text takes the I-beam, the link takes the hand and the border of
the split view takes the arrows of the width. A program names another shape
when it needs one: `Cursor.arrow`, `Cursor.text`, `Cursor.wait`,
`Cursor.progress`, `Cursor.crosshair`, `Cursor.move`,
`Cursor.resizeHorizontal`, `Cursor.resizeVertical`, `Cursor.resizeTopLeft`,
`Cursor.resizeTopRight`, `Cursor.pointer` and `Cursor.notAllowed`.

## The undo and the redo

| Widget | What it is |
|---|---|
| `UndoStack` | The stack of the changes that can be taken back. |
| `UndoRecord` | The record of one change that the stack takes back. |
| `TextUndoRecord` | The record of a change of the text of a field. |

```dart
final field = TextArea(text: 'Text');
final undo = CallbackCommand(
  name: 'undo',
  canExecute: () => field.canUndo,
  onExecute: () => field.undo(),
);

field.undoStack.addListener(undo.notifyChanged);
```

A field of text keeps the stack of its changes, so `Ctrl+Z` takes the last
change back and `Ctrl+Shift+Z` returns it. The letters that come one after
another are one step of the undo, and so are the letters that the Backspace key
takes away. The text of a paste or of a cut is a step of its own, and a move of
the caret ends the run of the letters. The undo brings the caret back to the
place where it stood before the change.

The stack tells about its changes, so a program can show the state of the undo
in a menu or in a button. A command of the undo says whether it can run, and
the button of the command that cannot run is grey.

The stack is a thing of its own, and a program keeps one for its own changes: a
record of `UndoRecord` tells how to take the change back and how to return it,
and two neighbouring records can join into one step. The stack keeps a hundred
changes at most, and the oldest one falls away when the stack is full.

## The fields of the input

| Widget | What it is |
|---|---|
| `SearchField` | The field of a search: the sign at its end takes the text away, and the program hears about every change of the text. |
| `NumberField` | The field of a number: the signs at its end and the arrow keys change the number by the step. |
| `SaveFileDialog` | The save dialog of the system: it asks for the name of the file and gives the path of it back. |

```dart
final search = SearchField();
search.addSearchHandler((field) => print(field.text));

final count = NumberField(value: 3, minimum: 0, maximum: 10, step: 1);

final path = await window.showSaveFileDialog(
  title: 'Save the file',
  defaultName: 'document.txt',
  filters: const [
    FileDialogFilter(name: 'Text', extensions: ['txt', 'md']),
  ],
);
```

The text of the field of a number is the truth of the number: a person may type
a number that is not there yet, and the field tells the program about it as
soon as it is a number. The `value` of the field is null while the text is not
a number.

## The fields of a choice

| Widget | What it is |
|---|---|
| `PickerField` | The base of the fields of a choice: the field shows the value and opens a popup under itself. |
| `DatePicker` | The field of a date: the calendar opens under the field. |
| `TimePicker` | The field of a time: the list of the hours and the minutes opens under the field. |
| `ColorPicker` | The field of a color: the grid of the colors opens under the field. |

```dart
final date = DatePicker(date: DateTime(2026, 12, 12));
date.addDateChangedHandler((picker) => print(picker.date));

final time = TimePicker(hour: 9, minute: 30);
final color = ColorPicker(selectedColor: const Color(0xFF3584E4));
```

The value of the field belongs to the program: the popup of the choice sets it
too, but the program may set it at any time. The Escape key closes the popup,
and the click outside of it closes it as well.

The popup stands on a card of its own: it has a fill, a frame and a room around
its content, so it does not lie on the content of the window. The theme paints
all of it, and the panel of the popup takes the colors of the field, so the
rules of the field paint the popup as well: `popup-background`,
`popup-border-color`, `popup-border-width`, `popup-text-color`,
`popup-muted-color`, `popup-chosen-color` and `popup-chosen-background`.

The calendar of the date shows the days of the month, the months of the year
and the years of a decade. The name of the month in the head opens the months
of the year, the year opens the years of a decade, and the arrows at the sides
of the head change the month, the year or the decade. The panel is as high as
the view it shows, so the popup of the field changes its size with it.

The keyboard walks through the calendar: the arrow keys move the choice over
the grid of the view — a day and a week in the days, a month and a row in the
months, a year and a row in the years — the Home and the End keys move it to
the edge of the grid, the Page Up and the Page Down keys move it by a month,
a year or a decade, and the Enter key takes the choice: a day ends the choice,
a month opens the days of it, and a year opens the months of it.

## The field of the suggestions

| Widget | What it is |
|---|---|
| `AutoCompleteBox` | A field with the suggestions: the ones that fit the text stand in a popup under the field. |

```dart
final city = AutoCompleteBox(
  suggestions: const ['Amsterdam', 'Berlin', 'Bruges'],
  visibleRows: 6,
);
city.addSearchHandler((box) => print(box.text));
city.addSuggestionChosenHandler((box) => print(box.text));
```

The rule of the fit belongs to the program: `match` is a function
`(suggestion, text) => bool`, and by default a suggestion fits when it begins
with the text of the field. The list holds the first `visibleRows` suggestions
(five by default), so a long list does not make the popup taller than the
window.

The arrow keys move the choice between the suggestions, the Enter key takes the
chosen one and puts its text into the field, and the Escape key closes the
list. The focus stays in the field while the list is open, so the text of the
field may go on while a person types.

The theme paints the list: the type of CSS is `auto-complete`, and it gives the
color of the text of a suggestion, the color and the fill of the chosen
suggestion, and the fill and the frame of the list.

## The popup of the window

| Widget | What it is |
|---|---|
| `PopupLayer` | The layer of the window that holds the open popup. |
| `PopupSurface` | The content of a popup that stands on a surface of its own. |

The popup of the window stands above its content and closes itself when a click
falls outside of it. It may have an arrow: the arrow stands between the popup
and the thing that opened it and points at it, so the popup looks like a part
of that thing. The size of the arrow (`arrowSize`) is the half of its width and
its height at the same time, and a size of zero means that the popup has no
arrow.

The arrow takes the colors of the surface of the content of the popup: the
content that stands on a surface of its own says so with `PopupSurface`, and
then the arrow looks like a part of the popup. The theme sets the size and the
colors of the arrow of the popups of the window: the type of CSS is
`popup-layer`.

The arrow points at the thing that opened the popup: it stands at the middle
of the part of the owner that the popup covers, so the arrow points at the
owner even when the owner is much wider than the popup. The frame of the popup
goes on into the slants of the arrow: the arrow is drawn on top of the surface
of the popup, its fill hides the place where the frame of the popup crosses
the arrow, and the frame of the arrow is the band between the outline of the
arrow and the fill of it, as wide as the frame of the popup. So the arrow
looks like a part of the popup and not like a piece that hangs on it.

The popup may fade in and fade out. `animationDuration` is the time the popup
takes to come and to go, and a time of zero means that the popup comes and goes
at once. The popup is closed at once when it goes, so the program does not
wait for the animation, but its content stays in the layer until the animation
is over, and the popup that fades out takes no clicks. The theme sets the time
of the animation: the property of CSS is `animation-duration` of the type
`popup-layer`, and the value is a time — `150ms` or `0.2s`.

The popup may also grow while it comes. `animationScale` is the size the popup
has at the beginning of the animation, and it grows to its full size while it
comes and shrinks back to it while it goes. The size of one means that the
popup does not change its size at all. The popup grows from the place where it
meets the thing that opened it: the tip of the arrow, or the middle of the edge
of the owner when the popup has no arrow. The growth changes the drawing of the
popup and not the place it takes in the layout, and the pointer follows the
popup that grows, so a click that stands on the popup reaches it. The theme
sets the size of the beginning of the animation: the property of CSS is
`animation-scale` of the type `popup-layer`, and the value is a plain number —
`0.85`.

## The window and the services

| Widget | What it is |
|---|---|
| `Window` | The window of the program and the host of its tree. |
| `Application` | The host, the theme and the orderly shutdown. |
| `FileDialog` / `FileDialogFilter` | The dialog of the system and its filters. |
| `Theme` / `Style` / `DuiSetter` | The look of the whole tree. |
| `SemanticsTree` | The description of the program for assistive technologies. |

```dart
final window = Window(
  title: 'DUI',
  width: 800,
  height: 600,
  content: content,
)..theme = aquaLightTheme;
```

The program may keep its window open: `onCloseRequested` is the question of
the program before the window goes away, and `close()` returns whether the
window closed. A window that the program did not let close stays open, and the
program closes it later when it lets it.

```dart
window.onCloseRequested = (window) {
  if (document.isSaved) return true;
  askAboutTheChanges();
  return false;
};
```

`doc/app.md` describes the window, the host and the services of the program in
detail, and `doc/themes.md` describes the theme.

## The child windows of the program

A window of the program may have a parent: a child window is a window of the
system that belongs to another one. It stands above its parent and goes away
with it.

| Widget | What it is |
|---|---|
| `Window.parent` | The window that owns the window. It is null for a window that stands alone. |
| `Window.isChild` | Whether the window belongs to another window. |
| `Window.isModal` | Whether the child window takes the input of its parent for itself. |
| `Window.isOpen` | Whether the window was shown and was not closed yet. |
| `Application.show` | Shows a window of the application and gives it a parent. |
| `Application.windows` | The windows of the application that stand open. |

```dart
final child = Window(
  title: 'Settings',
  width: 320,
  height: 200,
  content: content,
);
await application.show(child, parent: window);
```

The parent must stand on the screen already: the system keeps a child window
hidden until the parent of it is on the screen. The loop of the program lives
while any window of it stands open, and it draws the frames of all of them.

## What is not done yet

The layers of the widgets are not closed yet: the rest of layer 3 — the
`Splitter`, the `Expander` and the `RenderTransform` — is still to come. The
roadmap of the project is in [roadmap.md](roadmap.md).
