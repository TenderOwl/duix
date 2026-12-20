# duix

A retained-mode UI toolkit for Dart: a declarative tree of controls, retained
objects, real-time rendering through SDL3 and Skia, keyboard and mouse input,
IME, clipboard access, system dialogs, raster and vector pictures.

The package consists of the Dart part (`package:duix`) and the native library
`dui_native`, which draws the windows through Skia. The native library is
already built for the supported platforms and ships inside the package, so
users never have to build Skia themselves.

## Quick start

```bash
dart create myapp && cd myapp
dart pub add duix
```

`bin/main.dart`:

```dart
import 'package:duix/dui.dart';
import 'package:duix/native.dart';

Future<void> main() async {
  final counter = ObservableValue<int>(0);
  final label = Label(fontSize: 24)
    ..bind(
      Label.textProperty,
      counter.map((value) => 'Clicks: $value').asBinding(),
    );

  final window = Window(
    title: 'Hello',
    width: 480,
    height: 320,
    content: StackPanel(
      spacing: 12,
      padding: const EdgeInsets.all(20),
      children: [
        label,
        Button(
          content: Label(text: 'Increment', fontSize: 16),
          onClick: () => counter.value++,
        ),
      ],
    ),
  );

  await runApp(window);
}
```

`runApp` shows the window, runs its event loop until the user closes the
window and releases the native host afterwards. An application that needs the
host itself — for the diagnostics or for a second window — creates it and
calls `runWindow` on it:

```dart
final host = await SdlSkiaHost.initialize(diagnosticsEnabled: true);
try {
  await host.runWindow(window);
} finally {
  host.dispose();
}
```

The window of the system appears together with the first frame of the
application, so it never blinks with an empty window.

Run it:

```bash
dart run bin/main.dart
```

The `example/` folder holds more examples: a counter, a text gallery, a
TextBox, a TextArea, a CheckBox, a RadioButton, a Switch, a Slider, a
ProgressBar, a Separator, a Spacer, an Image, a link, a group box, a box, a
list, a combo box, a menu, a tree, a theme, the ready themes of the Aqua
style, a list of 100 000 items, a ScrollViewer, templates that place the
parts of a TextBox and a ScrollViewer, dialogs and file panels, the split
views with their sidebar and their panel over the content, the breakpoints
that change the state of the widgets of a window, the commands that a
button, a row of a menu and a hotkey run together, the menu bar of the
program with the hotkeys of the application, the shape of the pointer
that tells what the place under it does, the stack of the changes that
the field of text takes back with Ctrl+Z, the icons of the set of
Phosphor with the theme of the icons, and a text editor like the Notepad of
Windows, with a menu, a tab for every document, a panel of the styles of
the text, a file of the disk, the hotkeys of the commands and a question
before the changes are thrown away. The editor lays out the lines of the text
that are seen only, so a file of many megabytes opens at once and a change of
the zoom takes a moment.

## Themes

A theme describes the controls of a program in every state they can be in, and
the whole tree takes the look of the theme at once:

```dart
const accent = ThemeToken<Color>('accent');

const darkTheme = Theme(
  name: 'dark',
  tokens: {accent: Color(0xFF7AB7F0)},
  styles: [
    Style<Window>(
      setters: [
        DuiSetter(
          Window.backgroundProperty,
          StateValue.constant(Color(0xFF1E1E1E)),
        ),
      ],
    ),
    Style<Button>(
      setters: [
        DuiSetter(
          Button.backgroundProperty,
          StateValue(
            normal: Color(0xFF3A3A3A),
            hovered: Color(0xFF484848),
            pressed: Color(0xFF2C2C2C),
          ),
        ),
      ],
    ),
  ],
);

final window = Window(content: Button(content: Label(text: 'Go')))
  ..theme = darkTheme;
```

`StateValue` holds the value of every state of a control: the resting state,
the state under the pointer, the state under a pressed pointer, the state with
the keyboard focus and the state of a control that cannot be used. A state
without a value of its own falls back to the resting one.

`ThemeToken` is a named value that a program and a theme package share, so a
theme package is an ordinary Dart package that exports a theme or a function
that builds one. The theme of a window covers the theme of the application, and
the theme of an element covers the theme of its parent. The style of a control
itself and the value that the program set are always stronger than the style of
a theme.

The package holds two ready themes in the style of Mac OS X Jaguar:
`aquaLightTheme` and `aquaDarkTheme`. A program takes the look of Jaguar
without writing a theme of its own:

```dart
final window = Window(content: Button(content: Label(text: 'Go')))
  ..theme = aquaDarkTheme;
```

The `aquaTheme` function picks the theme of a mode, and the `aquaAccentToken`
token holds the accent color of the theme, so a program paints its own accents
with the same blue. The themes paint the colors of the controls and the shape
of the button, the fields, the frame and the check box: the radius of the
corners and the line around them. They paint the look of the body of every
control too — the gradient of its fill, the shine on its upper half and the
shadow under it. The other shapes stay with the templates of the toolkit.

The themes of Jaguar paint the details of Mac OS X as well: the focus of a
control is a halo around it, the scroll bar shows its arrows at one end of the
bar, and the default button of the window pulses. A button with
`Button.isDefault` is that default button, and the Return key takes it even
when the focus stands somewhere else.

The theme paints every control of the toolkit: the button, the label, the check
box, the radio button, the switch, the slider, the progress bar, the scroll
bar, the separator, the border, the text box, the text area, the combo box,
the menu, the menu bar and the tree. It paints the window itself too: a style of a theme reaches the window through
`Style<Window>` and gives it a background. Every color of a control is a
property that holds a `StateValue<Color>`, so a theme gives every control its
own color in every state, and the `resolvedColor` of a control gives the color
of the state the control is in right now.

## Signals

The controls with items tell about what happens with them, the way a desktop
toolkit does:

```dart
final list = ListView<String>(
  model: model,
  onItemClicked: (item) => print('clicked $item'),
  onItemDoubleClicked: (item) => print('double clicked $item'),
  onItemActivated: (item) => open(item),
);
```

A click chooses an item, the second click of a pair tells about the double
click and chooses the item, and a pair chooses the item once. The property
`activateOnSingleClick` moves the choice to a single click. The tree stands on
the same contract and tells apart when a node stands open and when it is
closed. The models tell about their items one by one too: `ListModel` tells the
items that come into it and the items that leave it, and `FilterModel` tells the
items that became visible and the ones that are hidden.

## Inspector

`packages/duix_inspector` is an inspector of a window, the way the inspector of
GTK works: a window of its own shows the tree of the elements of a program, the
pick mode chooses an element with the pointer and marks it in the window of the
program, the panel beside the tree shows every property of the chosen element —
the state of the element, the content of the control, the properties of the
look and every property that the classes of the element declare — and edits
them while the program runs, and the hotkey F12 opens the inspector and closes
it again.
It is a tool of the development, so a program turns it on behind a flag:

```dart
if (args.contains('--inspector')) {
  Inspector(target: window, application: application);
}
```

The package is not a part of `package:duix`: it depends on the toolkit through
a path and is not published with it. See
[its README](packages/duix_inspector/README.md).

## Documentation

- [Using the library](doc/usage.md) — the tree of the controls, the
  properties and their states, the bindings, the events, the focus, the
  models of the items and the signals of the items.
- [Building an application](doc/app.md) — the window, the host and the loop,
  the state of a program, the clipboard, the file dialogs and the tests
  without a screen.
- [The widgets of the set](doc/controls.md) — every widget of the toolkit
  with the properties that matter most.
- [Writing a new widget](doc/widgets.md) — what a widget consists of:
  the base classes, the properties, the state, the input, the focus, the
  semantics and the templates. The page ends with a whole widget.
- [Writing a theme](doc/themes.md) — what a theme consists of: the tokens,
  the styles, the order of the styles, the layers of the values and the way
  a theme reaches the controls. The page ends with a whole theme.
- [Deployment](doc/deployment.md) — where the native library comes from, the
  release bundle, the publishing, the compiled programs and the continuous
  integration.
- [Roadmap](doc/roadmap.md) — what is done, what is next, the known limits
  and the rules of the work.

## Where the native library comes from

The lookup order for `dui_native`:

1. An explicit path — the `libraryPath` argument or the `DUI_NATIVE_LIBRARY`
   environment variable.
2. Inside the installed package: `native/bin/<platform>-<architecture>/`,
   where the platform is `windows`, `macos` or `linux` and the architecture is
   `x64` or `arm64`. This is the path that works for an application started
   from source.
3. Next to the executable of the application.

`NativeBindings.libraryPath` reports the path the library was actually loaded
from, which is the first thing to look at when the loading fails.

### Compiled applications

A compiled executable keeps no package configuration, so it cannot find the
package on its own. Copy the library next to it:

```bash
dart compile exe bin/main.dart -o myapp.exe
dart run duix:setup_native .
./myapp.exe
```

`setup_native` takes the library and the ICU data file from the installed
package and puts them into the given directory (the current one by default).

## Supported platforms

| Platform | Architecture | State |
|---|---|---|
| Windows | x64 | built and verified |
| Windows | arm64 | not built |
| macOS | arm64 | built and verified |
| macOS | x64 | not built |
| Linux | x64 | built and verified |
| Linux | arm64 | not built |

The built library depends on system libraries only, so there are no extra
dependencies to install. The import table is checked by the packaging script.
`icudtl.dat` (the ICU data behind shaping and line breaking) ships next to the
library on Windows; on Linux and macOS Skia links the ICU data into the library
itself.

## Building the native library from source

This is only needed for development of the package itself: Skia and SDL3 are
built from source, which takes about half an hour and a lot of disk space.

```bash
python tools/bootstrap_native.py
```

It needs Visual Studio with the C++ workload (Windows), clang and GTK 4.10+
(Linux), or Xcode (macOS). The built library lands in `native/build/bin`.

## Packaging and publishing

```bash
python tools/package.py --dist
```

The script checks the runtime dependencies, builds the release bundle, places
the built library in `build/dist/<platform>-<architecture>/` and assembles
the package folder in `../duix-publish` with the sources, `bin/setup_native.dart`
and the native libraries of every platform that is present in the staging
folder. Builds of other platforms go into the same staging folder, so they can
be brought in from another machine.

The publishing folder lives outside the repository on purpose: pub hides
everything that the ignore rules of the repository exclude, and `build/` is
excluded.

```bash
dart pub publish --directory ../duix-publish
```

## Limitations

- A process holds one native host: SDL has a single global event queue, and
  the host owns every window of the application.
- Windows, macOS and Linux are supported, but the library is built for
  Windows x64, macOS arm64 and Linux x64 only — the other combinations have to
  be built.
- The frames are drawn with Ganesh on Vulkan when the machine has a Vulkan
  driver, and with CPU Skia otherwise: `DUIX_GPU=0` keeps every window on the
  CPU path, and a window goes back to it when the device is lost.
- The GPU path is verified on Windows only; macOS (through MoltenVK) and Linux
  are expected to work but have not been run yet.

## License

MIT — see [LICENSE](LICENSE).
