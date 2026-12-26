import 'dart:async';

import '../tactile_theme.dart';
import '../theme.dart';
import '../window.dart';
import 'sdl_skia_host.dart';

/// Shows the window, runs its event loop and releases the native host.
///
/// This is the shortest way to write an application: the loop runs until the
/// user closes the window, and the native host is released afterwards. An
/// application that needs the host itself — for the diagnostics or for a
/// second window — creates a [SdlSkiaHost] and calls
/// [SdlSkiaHost.runWindow] instead.
///
/// A window that has no theme of its own takes the light theme of Tactile, so
/// a program that says nothing about its look still gets one that is whole. A
/// program names another theme with [theme], and a window that already has a
/// theme keeps it.
Future<void> runApp(
  Window window, {
  String? libraryPath,
  bool diagnosticsEnabled = false,
  Theme? theme,
}) async {
  final host = await SdlSkiaHost.initialize(
    libraryPath: libraryPath,
    diagnosticsEnabled: diagnosticsEnabled,
  );
  try {
    window.theme ??= theme ?? tactileLightTheme;
    await host.runWindow(window);
  } finally {
    host.dispose();
  }
}
