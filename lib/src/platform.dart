/// The family of the system the program runs on.
///
/// The family tells the program how the window of the system looks: macOS
/// keeps the buttons of the window on the left of the title bar, Windows keeps
/// them on the right, and the rest of the systems keep them on the right too.
enum PlatformFamily {
  /// The system of Apple.
  macOS,

  /// The system of Microsoft.
  windows,

  /// The rest of the systems.
  other,
}
