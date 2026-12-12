# duix_inspector

An inspector for a window of [duix](../..), the way the inspector of GTK works:
a window of its own shows the tree of the elements of a program, and the pick
mode chooses an element with the pointer and marks it in the window of the
program.

The package is a tool of the development: a program adds it behind a flag or a
hotkey and ships without it.

## Using it

```dart
import 'package:duix/dui.dart';
import 'package:duix_inspector/duix_inspector.dart';

Future<void> main(List<String> args) async {
  final host = await SdlSkiaHost.initialize();
  final application = Application(host: host);
  final window = buildWindow();

  // The inspector is on when the flag of the program asks for it.
  if (args.contains('--inspector')) {
    Inspector(target: window, application: application);
  }

  await application.run(window);
}
```

The inspector binds its hotkey to the window at once: F12 opens the window of
the inspector and closes it again. The key needs no modifier, so a text control
that holds the focus takes nothing of it — the text controls of the toolkit turn
the italic on with every Control+I, whatever the Shift key does, so
Control+Shift+I never reaches the window. A program that wants another key
passes its own:

```dart
Inspector(
  target: window,
  application: application,
  hotkey: Hotkey('i', primary: true, shift: true, alt: true),
);
```

A program that wants the window of the inspector at once opens it itself once
the window of the program stands, so the inspector becomes a child of it:

```dart
final inspector = Inspector(target: window, application: application);
unawaited(
  Future<void>(() async {
    while (!window.isOpen) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    await inspector.open();
  }),
);
await application.run(window);
```

The window of the inspector holds the tree of the elements of the window — the
content of the window, its overlay, the layer of the hints and the layer of the
dialogs — and two buttons:

- **Pick an element** starts the pick mode. The element under the pointer is
  marked while the pointer moves, a click chooses it and ends the mode, and the
  Escape key ends the mode without a choice. The press that chooses an element
  belongs to the inspector, so the program under the pointer does not react to
  it.
- **Refresh** builds the tree again. The inspector also looks at the tree of the
  window twice a second and builds it again when the elements of the window
  change, so the tree follows the program.

A click on a node of the tree chooses the element and marks it in the window of
the program, and an element that was picked with the pointer is found in the
tree at once: the nodes that hold it open and its node is chosen.

The label above the tree tells the type of the chosen element, its name, its
style, its classes and the place it takes in the window.

## The properties of the chosen element

The panel beside the tree shows the properties of the chosen element and edits
them while the program runs:

- **The look** comes from the registry of CSS of the toolkit, so every property
  that a rule of CSS can set is there: the colors, the sizes, the insets, the
  frames, the fonts, the look of the body. The text of a value is the text of
  CSS — `#3584E4`, `18px`, `4 8`, `end` — and a property that holds a value for
  every state of the control keeps the values of the other states when its
  resting value is edited.
- **The content** comes from the controls themselves: the text of a label, of a
  field and of a check box, the flag of a check box, of a switch and of a radio
  button, the value, the least and the greatest value and the step of a slider,
  of a bar of progress and of a field of a number.
- **Every other property** comes from the classes of the element. The inspector
  reads the static fields of the class of the element, of its mixins and of its
  ancestors with the mirrors of Dart, so a property that no list of the
  inspector names is there as well: the icon of a button, the id and the classes
  of an element, the row and the column that a `Grid` attaches to a child, the
  left and the top that a `Canvas` attaches. A control of a program that
  declares a property of its own shows it too, without a line of code in the
  inspector.
- **The state** of the element — `isVisible` and `isEnabled` — stands at the
  top.

A value of such a property is edited when its type can be read from a text: a
flag, a whole number, a number, a text, a color, a set of insets, a time, a list
of texts, a value of an enumeration, and a value that holds a color or a look
for every state of a control. A property that may hold nothing takes nothing
when its field is empty. Every other value — a command, a template, a model, a
style, a transformation — is shown and left alone. The write goes through the
setter of the element when the element has one, so the steps that a setter takes
are not skipped, and the local value is written anyway when the setter drops a
value that equals the default.

The mirrors are not there in a program that was compiled ahead of time, so the
inspector belongs to a program that runs from its sources.

Every row holds the name of the property, the editor of its value, the name of
the layer the value comes from and the button that takes the local value away:

| Layer | Where the value comes from |
|---|---|
| `local` | The inspector wrote it. The button of the row takes it away. |
| `binding` | The program binds the property to its state. |
| `style`, `theme` | A style of the element or a style of the theme. |
| `inherited` | The parent of the element. |
| `default` | The default value of the property. |
| `animation` | An animation of the element. |

A flag is edited with a check box, a value of an enumeration with a list, and a
number, a color or a text with a field; a color stands beside its field as a
square. A value is written into the element at once, so the window of the
program shows it while it is typed, and a text that is not a value of the
property leaves the element alone and marks the row `invalid`.

A value that the inspector writes is a local value: it stands above the value
of a binding, of a style and of a theme, and the button `↺` of the row takes it
away, so the value that stood there comes back. The values of the element are
read again twice a second, and a field that holds the focus keeps the text that
is typed in it.

## What the package holds

- `Inspector` — the inspector itself: the hotkey, the window, the pick mode, the
  mark of the chosen element and the panel of the properties.
- `buildElementTree(Window)` — the tree of the elements of a window as
  `TreeNode<UIElement>`, and `buildElementNode(UIElement)` for one element.
- `describeElement(UIElement)` — the text of a node: the type of the element,
  the name of its part, its style, its classes and whether it is hidden or
  disabled.
- `findElementNode` and `pathToNode` — the search of a node by its element and
  the path from the root to it.
- `ElementHighlight` — the control that marks an element: a translucent fill
  with a line around it. It never takes the pointer.
- `propertiesOf(UIElement)` and `ElementProperty` — the properties of an
  element: the plain fields, the content of the control, the properties of
  the registry of CSS and every property that the classes of the element
  declare. `readProperty`, `parseProperty`, `writeProperty` and `resetProperty`
  read, parse, write and reset a value, `sourceOf` names the layer it comes from
  and `formatPropertyValue` writes it as a text.
- `mirroredPropertiesOf(UIElement)` — the properties that the mirrors of Dart
  find on the classes of an element, and `enumValuesOf(Type)` — the values of
  an enumeration.
- `PropertyPanel` and `PropertyRow` — the panel of the properties and its rows,
  with `ColorSwatch`, the square that shows a color.

## What it does not do yet

The inspector shows the tree, picks an element and edits its properties. It
does not show the boxes of the layout, it has no editor of styles and it cannot
edit a property whose value cannot be read from a text — a command, a template
or a model is shown and left alone.

## The example

`example/native_inspector.dart` is a small program with a few controls. Run it
with the inspector:

```bash
dart run example/native_inspector.dart --inspector
```

The flag `--smoke` runs the program without a person: it opens the inspector
through its hotkey, picks an element with the pointer, checks that the tree
stands and writes a value of a property into the element through the panel.
The flag `--diagnostics` turns the diagnostics of the native host on.

## Tests

```bash
dart pub get
dart analyze
dart test
```

The tests need no screen: a window lays out without a native host, so the tree,
the hotkey, the pick mode and the refresh of the inspector are checked in memory.
