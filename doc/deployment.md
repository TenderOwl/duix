# Deployment

The package consists of two parts: the Dart part (`package:duix`) and the
native library `dui_native`, which draws the windows through Skia. The native
library is already built for the supported platforms and ships inside the
package, so a program that depends on the package never builds Skia itself.

This page describes how the library is found on a user machine, how it is
built from source, how a release bundle is put together and how a program that
is compiled to an executable is shipped.

## Where the library comes from

The lookup order of `dui_native`:

1. An explicit path — the `libraryPath` argument of
   `SdlSkiaHost.initialize` or the `DUI_NATIVE_LIBRARY` environment variable.
2. Inside the installed package: `native/bin/<platform>-<architecture>/`,
   where the platform is `windows`, `macos` or `linux` and the architecture
   is `x64` or `arm64`. This is the path that works for an application
   started from source.
3. Next to the executable of the application.

`NativeBindings.libraryPath` reports the path the library was actually loaded
from, which is the first thing to look at when the loading fails.

On Windows the bundle keeps the native library and the ICU data file
together, because the ICU loader looks for `icudtl.dat` next to the library
or next to the executable. On Linux and macOS Skia links the ICU data into
the library, so the file is not part of the bundle there.

## Adding the package to a program

```bash
dart create myapp && cd myapp
dart pub add duix
```

The program imports the two libraries of the package:

```dart
import 'package:duix/dui.dart';
import 'package:duix/native.dart';
```

`package:duix/dui.dart` holds the tree of the controls, the models and the
themes. `package:duix/native.dart` holds the host, the bindings of the
native library and `runApp`.

## Building the native library from source

This is only needed for the development of the package itself: Skia and SDL3
are built from source, which takes about half an hour and a lot of disk space.

```bash
python tools/bootstrap_native.py
```

The script fetches the pinned versions of the dependencies, builds them and
builds the library into `native/build/bin`. It needs Visual Studio with the
C++ workload (Windows), clang and GTK 4.10+ (Linux), or Xcode (macOS). SDL is
built with Vulkan support and Skia with Ganesh on Vulkan, which is what the
windows draw with; no Vulkan SDK is needed, because the library asks SDL for
the Vulkan library of the system at run time.

The other modes of the script are handy while working on the toolkit:

```bash
python tools/bootstrap_native.py --check      # check the tools without building
python tools/bootstrap_native.py --run       # build and run the counter example
python tools/bootstrap_native.py --smoke     # build and run the smoke example
python tools/bootstrap_native.py --repair    # rebuild the library without the dependencies
```

If Dart is not in `PATH`, the path to it is given with `--dart`.

## The GPU path

The windows draw their frames with Ganesh on Vulkan when the machine has a
Vulkan driver, and with CPU Skia otherwise. CMake checks that the Skia it links
was built with Vulkan: a Skia without it produces a library that has no GPU path
at all.

A window goes back to the CPU path when the machine has no Vulkan device and
when the swapchain of the window cannot be made. A lost device is another
matter: the device is shared by every window of the process, so the windows
lose it together, drop what they hold on it, and come back to the GPU on the
next frame with a device that was made anew. A window that cannot bind to the
new device draws with the CPU path from then on.

| Variable | What it does |
|---|---|
| `DUIX_GPU=0` | Keeps every window on the CPU path. |
| `DUIX_GPU_VERBOSE=1` | Prints the device of the GPU and the reason a window went back to the CPU path. |
| `DUIX_GPU_FAKE_LOSS=<frames>` | Loses the device on purpose after a number of frames, once in the life of the process. A test uses it to see what the windows do when the device goes away. |

The GPU path is verified on Windows. macOS needs MoltenVK and Linux needs a
Vulkan driver of the distribution; where they are missing, the windows draw
with the CPU path.

A program can pick the path itself instead of the environment:
`SdlSkiaHost.setGpuEnabled` answers for the windows that are made from now on,
and `SdlSkiaHost.isGpuWindow` tells whether a window draws with the GPU. The
windows that are already open keep the path they were made with. The
diagnostics of a window carry the path too, so a frame counter that is printed
with them says which path it counted.

## The release bundle

The packaging script installs the library with the CMake install rules,
reports the runtime dependencies of the library, builds a reproducible
archive and checks that a program loads the library from the bundle:

```bash
python tools/package.py
```

The script catches a private dependency before a release and not on a user
machine. A dependency is private when it is not part of the operating system
and has to be shipped next to the library: on Linux only the libraries of the
build tree of the project count as private, on macOS the libraries with an
`@rpath` and on Windows the DLLs that are not in `System32`.

The distribution folder is what gets published:

```bash
python tools/package.py --dist
```

It places the built library in `build/dist/<platform>-<architecture>/` and
assembles the package folder in `../duix-publish` with the sources,
`bin/setup_native.dart` and the native libraries of every platform that is
present in the staging folder. The library of another platform is brought in
from another machine — the artifact of the native job of the CI holds it.

The other flags of the script:

| Flag | What it does |
|---|---|
| `--check-only` | Only the runtime dependencies of the library. |
| `--no-verify` | Skips the check that loads the library from the bundle. |
| `--skip-install` | Builds the bundle from the build directory, without the install rules. |
| `--version <v>` | The version of the package in the bundle. |
| `--staging <dir>` | The folder of the built libraries. |
| `--dist-output <dir>` | The folder of the package that gets published. |

The publishing folder lives outside the repository on purpose: pub hides
everything that the ignore rules of the repository exclude.

## Publishing

```bash
dart pub publish --directory ../duix-publish
```

The version of the package lives in `pubspec.yaml`. A release bumps it and
adds the changes to `CHANGELOG.md`.

The whole runbook of a release — the build of the library of every platform,
the artifacts of the CI, the check of the distribution and the publication —
is in [release.md](release.md).

## A compiled program

A compiled executable keeps no package configuration, so it cannot find the
library on its own. Copy the library next to it:

```bash
dart compile exe bin/main.dart -o myapp.exe
dart run duix:setup_native .
./myapp.exe
```

`setup_native` takes the library and the ICU data file from the installed
package and puts them into the given directory — the current one by default.
In an AOT build the package configuration is not available, so the library
cannot be found by itself.

## The continuous integration

The workflow `.github/workflows/ci.yml` has two jobs.

The Dart job runs on every push and every pull request and needs no native
dependencies: it checks the formatting, the analyzer and the tests on
Windows, macOS and Linux.

```bash
dart format --output=none --set-exit-if-changed lib example test
dart analyze
dart test --exclude-tags clipboard,native
```

The native job compiles SDL3 and Skia from source, which is far too heavy for
a hosted runner to do on every push, so it runs on demand and on a weekly
schedule and reports its result without blocking a pull request. It builds
the library on Windows, Linux and macOS, runs the native tests and the smoke
example, assembles the distribution folder and publishes the built library of
every platform as an artifact.

The clipboard tests stay excluded there: a runner has no user session that
owns the system clipboard. On Linux the window based checks run under a
virtual display, and on macOS they are skipped — the runner has no window
server.

## The platforms

| Platform | Architecture | State |
|---|---|---|
| Windows | x64 | built and verified |
| Windows | arm64 | not built |
| macOS | arm64 | built and verified |
| macOS | x64 | not built |
| Linux | x64 | built and verified |
| Linux | arm64 | not built |

The built library depends on the system libraries only, so there are no extra
dependencies to install. The import table is checked by the packaging script.

## The limits of the deployment

- A process holds one native host: SDL has a single global event queue, and
  the host owns every window of the application.
- The native ABI is version 32. A change of the ABI means a new build of the
  library for every platform, so the version of the ABI grows only when the
  boundary between the Dart part and the native part really changes. Since ABI
  14 the pointer events carry the state of the modifier keys, so a program can
  tell a click with Ctrl or Shift from a plain one. Since ABI 15 the layout of
  a text carries the spans of the text, so a text may be bold in one place,
  colored in another and a link in a third. Since ABI 16 the layout of a text
  knows the place of an object, since ABI 17 a window can be a child of another
  one, since ABI 18 the system dialog of a file is one call with a flag, and
  since ABI 19 the drawing of an element can be scaled and turned, since ABI 20
  a span of a text may be struck through, since ABI 21 the drawing of a
  text carries the transparency of the layer, so the colours of the spans of a
  text fade with it, since ABI 22 the host can pick the path of the windows
  that follow and a window can tell whether it draws with the GPU, and since
  ABI 23 a window can cover the display it stands on, since ABI 24 a
  window can move to another display, follows the display it stands on and
  keeps the size of its content when the scale of that display differs, and
  since ABI 25 a frame tells the caller when the whole window has to be
  painted, since ABI 26 the scroll of a window follows the scroll
  direction of the system, since ABI 27 the layout of a text carries the
  weight of its font, and since ABI 28 the title of a window that is already on
  the screen can be changed, and since ABI 29 a window may lose the frame of
  the system, name the regions that drag it and the border that resizes it, the
  window may be hidden in the taskbar or take the whole screen of its display,
  and the host may ask the system for the family of it, and since ABI 30 the
  drawing of a window may be cut to a rounded rectangle, and since ABI 31 a
  window may keep the alpha of every pixel of its frame, so the corners of the
  window are cut by the alpha of the frame and are smooth, and since ABI 32 a
  shape may be drawn and cut with the corners of a squircle, so the corners of
  a window, of a card, of a popup and of a dialog are curves of their own.
- A shape with the corners of a squircle takes a little more of the edge than
  the radius names: the corner reaches (1 + smoothing) radii along every side
  of the shape, so the smoothing of a small shape is reduced when two corners
  would meet each other.
- A window that keeps the alpha of every pixel of its frame has no shadow of the
  system: Windows and macOS take the shadow away from such a window, because
  the system blends the pixels of the window with the desktop under it. The
  program may draw the shadow of such a window itself.
- The GPU path is verified on Windows. macOS needs MoltenVK and Linux needs a
  Vulkan driver of the distribution; where they are missing, the windows draw
  with the CPU path.
- The bridges of accessibility are done for Windows only. The bridges of
  macOS and Linux need machines of their own.
