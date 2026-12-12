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

## What the package holds

- `Inspector` — the inspector itself: the hotkey, the window, the pick mode and
  the mark of the chosen element.
- `buildElementTree(Window)` — the tree of the elements of a window as
  `TreeNode<UIElement>`, and `buildElementNode(UIElement)` for one element.
- `describeElement(UIElement)` — the text of a node: the type of the element,
  the name of its part, its style, its classes and whether it is hidden or
  disabled.
- `findElementNode` and `pathToNode` — the search of a node by its element and
  the path from the root to it.
- `ElementHighlight` — the control that marks an element: a translucent fill
  with a line around it. It never takes the pointer.

## What it does not do yet

The first version shows the tree and picks an element. It does not edit the
properties of an element, it does not show the boxes of the layout and it has no
editor of styles.

## The example

`example/native_inspector.dart` is a small program with a few controls. Run it
with the inspector:

```bash
dart run example/native_inspector.dart --inspector
```

The flag `--smoke` runs the program without a person: it opens the inspector
through its hotkey, picks an element with the pointer and checks that the tree
stands. The flag `--diagnostics` turns the diagnostics of the native host on.

## Tests

```bash
dart pub get
dart analyze
dart test
```

The tests need no screen: a window lays out without a native host, so the tree,
the hotkey, the pick mode and the refresh of the inspector are checked in memory.
