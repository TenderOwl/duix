import 'dart:async';

import 'hotkey.dart';
import 'icon_theme.dart';
import 'tactile_theme.dart';
import 'theme.dart';
import 'window.dart';

/// The application that owns the windows of a process.
///
/// The application shows a window and runs its event loop until the window is
/// closed. The native host stays alive, so a second window can be opened
/// while the first one is running.
final class Application {
  Application({required this.host, Theme? theme})
    : theme = theme ?? tactileLightTheme;

  final NativeHost host;

  /// The theme of the application.
  ///
  /// The theme is the theme of every window that has no theme of its own, so a
  /// program sets its look in one place. A window that has a theme of its own
  /// keeps it.
  ///
  /// An application that names no theme takes the light theme of Tactile, so a
  /// program that says nothing about its look still gets one that is whole. A
  /// program that wants no theme at all sets the theme to null.
  Theme? theme;

  /// The registry of the hotkeys of the application.
  ///
  /// The hotkeys of the application work in every window of it: the program
  /// binds the command of its menu bar once, and every window of the program
  /// runs it. The window looks at its own registry first, so the hotkey of a
  /// window wins over the hotkey of the application.
  final HotkeyRegistry hotkeys = HotkeyRegistry();

  /// The theme of the icons of the application.
  ///
  /// The icons of the application work in every window of it: the program puts
  /// the set of its icons here once, and every window of the program shows
  /// them. The window looks at its own theme first, so the icons of one window
  /// can differ from the icons of the others.
  final IconTheme iconTheme = IconTheme();

  bool _running = false;
  final _windows = <Window>[];

  /// Takes the window into the application.
  ///
  /// The window gets the theme of the application, if it has no theme of its
  /// own, and the registry of the hotkeys of the application.
  void attach(Window window) {
    final theme = this.theme;
    if (theme != null && window.theme == null) {
      window.theme = theme;
    }
    window.applicationHotkeys = hotkeys;
    window.applicationIconTheme = iconTheme;
  }

  /// The windows of the application.
  ///
  /// The list holds the windows that the application showed and that stand
  /// open now.
  List<Window> get windows =>
      List<Window>.unmodifiable(_windows.where((window) => window.isOpen));

  /// Shows the window as a window of the application.
  ///
  /// The window gets the theme of the application and the registry of the
  /// hotkeys of it, so the commands of the program work in it. A window with a
  /// parent is a child of it: the child stands above the parent and goes away
  /// with it.
  Future<void> show(Window window, {Window? parent}) async {
    attach(window);
    window.parent = parent;
    if (!_windows.contains(window)) _windows.add(window);
    await host.showWindow(window);
  }

  /// Shows the window and runs its event loop until the window is closed.
  ///
  /// The call returns when the user closes the window, so it blocks the
  /// application until then.
  Future<void> run(Window mainWindow) async {
    if (_running) throw StateError('The application is already running.');
    attach(mainWindow);
    if (!_windows.contains(mainWindow)) _windows.add(mainWindow);
    _running = true;
    try {
      await host.runWindow(mainWindow);
    } finally {
      _running = false;
    }
  }

  /// Closes the window and stops the application.
  Future<void> shutdown(Window window) async {
    await host.closeWindow(window);
    _running = false;
  }
}
