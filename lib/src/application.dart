import 'dart:async';

import 'hotkey.dart';
import 'icon_theme.dart';
import 'theme.dart';
import 'window.dart';

/// The application that owns the windows of a process.
///
/// The application shows a window and runs its event loop until the window is
/// closed. The native host stays alive, so a second window can be opened
/// while the first one is running.
final class Application {
  Application({required this.host, this.theme});

  final NativeHost host;

  /// The theme of the application.
  ///
  /// The theme is the theme of every window that has no theme of its own, so a
  /// program sets its look in one place. A window that has a theme of its own
  /// keeps it.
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

  /// Shows the window and runs its event loop until the window is closed.
  ///
  /// The call returns when the user closes the window, so it blocks the
  /// application until then.
  Future<void> run(Window mainWindow) async {
    if (_running) throw StateError('The application is already running.');
    attach(mainWindow);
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
