import 'dart:io';
import 'dart:typed_data';

import '../file_reader.dart';

/// Reads the files of the machine.
///
/// The reader is the part of the backend that touches the disk, so the
/// public layer stays free of the file system.
final class IoFileReader implements FileReader {
  const IoFileReader();

  @override
  Future<Uint8List> read(String path) => File(path).readAsBytes();
}
