# Building an application

An application of this toolkit is a tree of controls that a window shows, and
a loop that keeps the window alive while the user works with it. This page
describes how a program is put together: how it starts, how it keeps its
state, how it answers the user and how it is checked without a screen.

## The shortest program

`runApp` shows a window, runs the event loop until the user closes the window
and releases the native host afterwards:

```dart
import 'package:duix/dui.dart';
import 'package:duix/native.dart';

Future<void> main() async {
  final window = Window(
    title: 'Hello',
    width: 480,
    height: 320,
    content: Label(text: 'Hello', fontSize: 24),
  );
  await runApp(window);
}
```

The window appears together with the first frame of the application, so it
never blinks with an empty window.

## The host and the loop

An application that needs the host itself — for the diagnostics, for the
clipboard or for a second window — creates a `SdlSkiaHost` and keeps it:

```dart
final host = await SdlSkiaHost.initialize(
  diagnosticsEnabled: false,
);
try {
  await host.runWindow(window);
} finally {
  host.dispose();
}
```

The host owns the native library and every window of the process. SDL has one
global queue of events, so a process holds one host: a second host in the same
process is refused with a clear message.

`Application` is the same thing with a theme and an orderly shutdown:

```dart
final application = Application(host: host);
try {
  await application.run(window);
} finally {
  host.dispose();
}
```

A program that draws the frames itself takes the loop apart:

```dart
while (host.isOpen(window)) {
  host.pumpEvents();
  host.presentWindow(window);
  await Future<void>.delayed(const Duration(milliseconds: 16));
}
```

`pumpEvents` takes the events of the system and gives them to the window,
`presentWindow` draws the frame. `waitForEvent` waits for the next event
instead of spinning.

## The window

The window holds the tree and the state that belongs to the whole program:

```dart
final window = Window(
  title: 'DUI — ListView',
  width: 560,
  height: 620,
  background: Colors.white,
  content: StackPanel(children: [list]),
)..theme = aquaLightTheme;
```

The size of the window is in logical pixels, and the window knows the scale of
the display it stands on. The logical pixels of the window are the logical
pixels of the display: a window of 320 logical pixels has twice as many pixels
on a screen that shows every logical pixel as two. `resize` changes the size,
`updateLayout` measures and places the tree again, `close` closes the window.

`title` is the name that the system shows for the window, and a window that is
already on the screen takes a new title at once, so a program that shows the
name of the document that stands in front keeps the title of the window in step
with it:

```dart
window.title = '${document.name} — Notepad';
```

The program may keep the window open: `onCloseRequested` is the question of the
program before the window goes away, and `close()` returns whether the window
closed. A window that the program did not let close stays open, so a program
that asks about the changes of the document keeps the document on the screen.

```dart
window.onCloseRequested = (window) {
  if (document.isSaved) return true;
  askAboutTheChanges();
  return false;
};
```

The frame of the window belongs to the system, and the program may take it
away: `hasSystemFrame = false` leaves the window without the frame of the
system, and the program draws the title bar of the window itself — `HeaderBar`
from `doc/controls.md`. A window without the frame of the system keeps no
border of the system, so `resizeBorder` names the width of the border that
resizes the window, and the empty room of the title bar becomes a region of the
drag (`window.dragRegions`).

Such a window may round its corners: `cornerRadius` names the radius of them.
A window without the frame of the system draws into a buffer that keeps the
alpha of every pixel, so the frame paints the background of the window as a
rounded rectangle and the pixels outside of it stay clear. The system blends
those pixels with the desktop under the window, so the corners of the window
are round and smooth, and the desktop shows through them. The drawing of the
window is cut to the rounded shape as well, so the content of the window does
not reach into the corners. The line around the window is `borderColor` with
the width of `borderWidth`, and it is drawn over everything the window shows,
so it stands over the button that closes the window as well. A window that
takes the whole screen of the display keeps the corners of the system, so the
radius does nothing there.

`cornerSmoothing` says how much of a corner is a curve of its own. The value
is a number from zero to one: zero keeps the quarter of a circle, and one
makes the corner a curve that is made of curves alone. A number of 0.6 gives
the squircle of Figma and of Apple, where the curve of the corner goes on
without a break in its bend, so the corner looks softer. The smoothing of the
window is a number of the same kind, and the line around the window and the
cut of its drawing are made of the same curve, so no gap shows between them.

The system of the window has to know that the window keeps the alpha of its
pixels when the window is made, so a window that loses the frame of the system
after it was shown keeps the frame of the system.

```dart
final window = Window(
  title: 'Notes',
  content: HeaderBar(center: Label(text: 'Notes'), end: [saveButton]),
)
  ..hasSystemFrame = false
  ..resizeBorder = 6;
```

The window knows the system it runs on: `window.platform` names the family of
it — `PlatformFamily.macOS`, `PlatformFamily.windows` or
`PlatformFamily.other`. The buttons of the window follow it: macOS keeps them
at the left of the title bar, and the rest of the systems keep them at the
right. The program may also move the window itself: `window.minimize()`,
`window.maximize()`, `window.restore()` and `window.isMaximized`.

The window is also the host of the services a program needs: the focus
manager, the popup layer, the clipboard, the file dialogs and the tree of
semantics.

A window may have a parent: then it is a child window of the system that
stands above its parent and goes away with it. The program shows such a window
with `Application.show` and the name of the parent, and the list of the open
windows of the program is `Application.windows`.

```dart
final child = Window(title: 'Settings', width: 320, height: 200, content: content);
await application.show(child, parent: window);
```

```dart
window.focusManager.focusedElement;
window.overlay;
window.semanticsTree;
```

## The shape of an application

The state of a program lives in `ObservableValue` objects, and the controls
are bound to them. The program never writes into a control directly:

```dart
final counter = ObservableValue<int>(0);
final label = Label(fontSize: 24)
  ..bind(
    Label.textProperty,
    counter.map((value) => 'Clicks: $value').asBinding(),
  );

Button(
  content: Label(text: 'Increment', fontSize: 16),
  onClick: () => counter.value++,
);
```

The tree of the window is split into parts that each do one thing, and a
panel holds them together:

```dart
Window(
  content: StackPanel(
    spacing: 12,
    padding: const EdgeInsets.all(20),
    children: [
      Label(text: 'Settings', fontSize: 24),
      DockPanel(children: [sidebar, content]),
      StatusRow(),
    ],
  ),
);
```

A part of the tree that is built from data gets its data through the data
context, and the item template of an items control builds one element per
item:

```dart
final list = ListView<String>(
  model: model,
  itemTemplate: (item) => Label(text: item, fontSize: 15),
);
```

A window of a program that shows two parts — a sidebar and a page — is built
of a `NavigationSplitView` and two bars of their own. The bar over the sidebar
keeps the fill of the sidebar and the bar over the page keeps the fill of the
canvas, and a button that moves from one bar to the other comes back with the
sidebar:

```dart
final split = NavigationSplitView(
  sidebar: sidebarColumn,
  content: contentColumn,
  sidebarWidth: 230,
  minSidebarWidth: 180,
  maxSidebarWidth: 320,
);

void toggleSidebar() {
  if (split.collapsed) {
    split.collapsed = false;
    sidebarBar.start = [menuButton, searchField];
    contentBar.start = [title];
  } else {
    split.collapsed = true;
    sidebarBar.start = [searchField];
    contentBar.start = [menuButton, title];
  }
}
```

The `example/split_showcase.dart` program is a whole screen of this shape: a
sidebar with a tree, two bars of their own, cards with settings and the palette
of the commands over the content.

The foot of the sidebar and the foot of the content stand under one hairline of
the theme, so the line runs across the whole window and the bottom of it reads
as one strip. The two feet keep the same padding, so their lines stand at the
same height:

```dart
// The foot of the sidebar.
StackPanel(
  orientation: Orientation.horizontal,
  spacing: 8,
  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
  children: [themeLabel..expandsHorizontally = true, themeButton],
);

// The foot of the content.
StackPanel(
  orientation: Orientation.horizontal,
  spacing: 12,
  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
  children: [cancelButton, spacer, applyButton],
);
```

The controls at the end of a row of a card are of one width, so their left
edges stand in one line and the card reads as a table of the settings:

```dart
const double controlWidth = 240;

titleField
  ..minWidth = controlWidth
  ..maxWidth = controlWidth;
cornerStyle
  ..minWidth = controlWidth
  ..maxWidth = controlWidth;
```

`doc/usage.md` describes the properties, the bindings, the events and the
models of the library in detail.

## What the user does

A control answers the user through handlers. A handler of a button is added by
the constructor, a handler of anything else by `addHandler`:

```dart
final button = Button(content: Label(text: 'Go'))
  ..addClickHandler(() => print('go'));

button.addHandler(UIElement.keyDown, (sender, args) {
  if (args.key == 'escape') close();
});
```

The event comes with the place of the pointer, the button of the pointer, the
key and the modifiers. A handler that took the event sets `args.handled = true`,
and the event stops there.

A control that takes the focus says so, and the focus manager moves the focus
with the Tab key:

```dart
class SearchField extends TextBox {
  @override
  bool get isFocusable => true;
}
```

## The clipboard and the file dialogs

The window keeps the clipboard of the system:

```dart
window.writeClipboardText('hello');
final text = window.readClipboardText();
```

The clipboard holds more than plain text. The mime types of the buffer tell
what it holds, and the formats are read and written by their mime type:

```dart
window.writeClipboardData({
  ClipboardMimeTypes.plainText: utf8.encode('hello'),
});
final types = window.readClipboardMimeTypes();
```

A control reaches the clipboard through the window it stands in:

```dart
element.window?.readClipboardText();
```

The file dialog of the system opens through the window as well:

```dart
final path = await window.showOpenFileDialog(
  title: 'Open a file',
  filters: [FileDialogFilter(name: 'Text', extensions: ['txt'])],
);
```

## Diagnostics

The host collects the numbers of the work of the window: the frames, the
passes of the layout and the painting, the size of the display and the rate of
the frames.

```dart
final diagnostics = host.diagnosticsFor(window);
print(diagnostics);
```

`host.nativeHandle(window)` gives the native handle of the window, and
`host.isOnScreen(window)` tells whether the window stands on the screen.

## Tests without a screen

The window dispatches the events of the user itself, so a test can work with
a control without a native host:

```dart
final window = Window(width: 240, height: 200, content: list);
window.updateLayout();
window.dispatchPointerDown(Point(10, 25));

expect(list.selectedItem, 'two');
```

`dispatchKeyDown`, `dispatchPointerMove`, `dispatchPointerUp`,
`dispatchMouseWheel`, `dispatchTextInput` and `dispatchTextEditing` do the
same for the rest of the input. The frame is drawn into a
`RecordingDrawingContext`, which keeps the commands instead of painting them:

```dart
final renderer = RecordingDrawingContext();
window.renderFrame(renderer);

final texts = renderer.commands.whereType<DrawTextCommand>();
```

The example of every widget in `example/` runs in this mode with `--smoke`,
and it is the way the toolkit checks itself.
