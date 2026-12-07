import 'dart:typed_data';

/// Reads the bytes of a file.
///
/// The window has a reader, so a control that needs the contents of a file
/// asks the window for it. A window without a file backend cannot read
/// anything.
abstract interface class FileReader {
  /// Reads the file at [path].
  ///
  /// Throws a [StateError] when the file cannot be read.
  Future<Uint8List> read(String path);
}

/// A reader that cannot read anything.
///
/// A window without a file backend uses it, so a request to read a file fails
/// with a clear message instead of a null pointer.
final class UnavailableFileReader implements FileReader {
  const UnavailableFileReader();

  @override
  Future<Uint8List> read(String path) async {
    throw StateError(
      'The window has no file backend, so it cannot read files.',
    );
  }
}
