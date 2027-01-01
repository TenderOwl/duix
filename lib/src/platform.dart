/// The family of the system the program runs on.
///
/// The family tells the program how the window of the system looks: macOS
/// keeps the buttons of the window on the left of the title bar, Windows keeps
/// them on the right, and Linux keeps them on the right as well, but they are
/// the round buttons of GNOME.
enum PlatformFamily {
  /// The system of Apple.
  macOS,

  /// The system of Microsoft.
  windows,

  /// The system of Linux.
  ///
  /// The buttons of the window are the round buttons of GNOME. The native
  /// layer answers this family for Linux and for the other systems of Unix,
  /// because the desktop of GNOME stands on all of them.
  linux,

  /// The rest of the systems.
  other,
}
