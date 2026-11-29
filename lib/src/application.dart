import 'dart:async';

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
  /// The theme is the theme of every window that has no theme of its own, so
  /// a program sets its look in one place. A window that has a theme of its
  /// own keeps it.
  Theme? theme;

  bool _running = false;

  /// Shows the window and runs its event loop until the window is closed.
  ///
  /// The call returns when the user closes the window, so it blocks the
  /// application until then.
  Future<void> run(Window mainWindow) async {
    if (_running) throw StateError('The application is already running.');
    final theme = this.theme;
    if (theme != null && mainWindow.theme == null) {
      mainWindow.theme = theme;
    }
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
