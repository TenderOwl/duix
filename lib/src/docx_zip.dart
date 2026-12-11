import 'dart:io';
import 'dart:typed_data';

/// One file of a ZIP archive.
final class ZipFile {
  const ZipFile(this.name, this.data);

  /// The name of the file inside the archive.
  final String name;

  /// The bytes of the file.
  final List<int> data;
}

/// The reader of the ZIP archives.
///
/// The archive of a document of Word is a ZIP: the files of the archive are
/// the parts of the document. The reader knows the two ways of keeping a file
/// inside the archive: as it is and squeezed.
///
/// The reader needs `dart:io` for the squeeze, because the squeeze of the
/// archives is a part of the library of the system.
final class ZipReader {
  /// Reads the archive of the bytes.
  ///
  /// The method throws a [FormatException] when the bytes are not an archive.
  ZipReader(List<int> bytes) {
    final data = Uint8List.fromList(bytes);
    final view = ByteData.sublistView(data);
    final end = _findEndOfCentralDirectory(data);
    final count = view.getUint16(end + 10, Endian.little);
    var offset = view.getUint32(end + 16, Endian.little);
    for (var index = 0; index < count; index++) {
      if (offset + 46 > data.length) {
        throw const FormatException('The archive of the files is broken.');
      }
      if (view.getUint32(offset, Endian.little) != _centralSignature) {
        throw const FormatException('The archive of the files is broken.');
      }
      final method = view.getUint16(offset + 10, Endian.little);
      final compressedSize = view.getUint32(offset + 20, Endian.little);
      final nameLength = view.getUint16(offset + 28, Endian.little);
      final extraLength = view.getUint16(offset + 30, Endian.little);
      final commentLength = view.getUint16(offset + 32, Endian.little);
      final local = view.getUint32(offset + 42, Endian.little);
      final name = String.fromCharCodes(
        data.sublist(offset + 46, offset + 46 + nameLength),
      );
      _files.add(
        ZipFile(name, _readFile(view, data, local, method, compressedSize)),
      );
      offset += 46 + nameLength + extraLength + commentLength;
    }
  }

  static const int _endSignature = 0x06054b50;
  static const int _centralSignature = 0x02014b50;
  static const int _localSignature = 0x04034b50;

  final List<ZipFile> _files = <ZipFile>[];

  /// The files of the archive.
  List<ZipFile> get files => List<ZipFile>.unmodifiable(_files);

  /// The file with the given name, if the archive has one.
  ZipFile? file(String name) {
    for (final entry in _files) {
      if (entry.name == name) return entry;
    }
    return null;
  }

  /// The place of the record that ends the archive.
  static int _findEndOfCentralDirectory(Uint8List data) {
    if (data.length < 22) {
      throw const FormatException('The bytes are not an archive of files.');
    }
    final view = ByteData.sublistView(data);
    final start = data.length - 22;
    for (var offset = start; offset >= 0; offset--) {
      if (view.getUint32(offset, Endian.little) == _endSignature) return offset;
    }
    throw const FormatException('The bytes are not an archive of files.');
  }

  /// The bytes of the file that lies at the place.
  static List<int> _readFile(
    ByteData view,
    Uint8List data,
    int local,
    int method,
    int compressedSize,
  ) {
    if (local + 30 > data.length ||
        view.getUint32(local, Endian.little) != _localSignature) {
      throw const FormatException('The archive of the files is broken.');
    }
    final nameLength = view.getUint16(local + 26, Endian.little);
    final extraLength = view.getUint16(local + 28, Endian.little);
    final start = local + 30 + nameLength + extraLength;
    final end = start + compressedSize;
    if (end > data.length) {
      throw const FormatException('The archive of the files is broken.');
    }
    final bytes = data.sublist(start, end);
    if (method == 0) return bytes;
    if (method == 8) {
      try {
        return ZLibCodec(raw: true).decode(bytes);
      } on FormatException {
        throw const FormatException('The file of the archive is broken.');
      }
    }
    throw const FormatException(
      'The archive keeps the files in a way that the toolkit does not know.',
    );
  }
}

/// The writer of the ZIP archives.
///
/// The writer squeezes the files, so the archive of a document of Word is
/// small. The writer needs `dart:io` for the squeeze, because the squeeze of
/// the archives is a part of the library of the system.
final class ZipWriter {
  final List<_ZipEntry> _entries = <_ZipEntry>[];

  /// The files of the archive.
  List<ZipFile> get files => List<ZipFile>.unmodifiable(
    _entries.map((entry) => ZipFile(entry.name, entry.data)),
  );

  /// Puts a file into the archive.
  void add(String name, List<int> data) {
    _entries.add(_ZipEntry(name, Uint8List.fromList(data)));
  }

  /// The bytes of the archive.
  List<int> build() {
    final output = BytesBuilder(copy: false);
    final offsets = <int>[];
    for (final entry in _entries) {
      offsets.add(output.length);
      final compressed = ZLibCodec(raw: true).encode(entry.data);
      final name = Uint8List.fromList(entry.name.codeUnits);
      final header = ByteData(30);
      header.setUint32(0, 0x04034b50, Endian.little);
      header.setUint16(4, 20, Endian.little);
      header.setUint16(6, 0, Endian.little);
      header.setUint16(8, 8, Endian.little);
      header.setUint16(10, 0, Endian.little);
      header.setUint16(12, 0, Endian.little);
      header.setUint32(14, crc32(entry.data), Endian.little);
      header.setUint32(18, compressed.length, Endian.little);
      header.setUint32(22, entry.data.length, Endian.little);
      header.setUint16(26, name.length, Endian.little);
      header.setUint16(28, 0, Endian.little);
      output
        ..add(header.buffer.asUint8List())
        ..add(name)
        ..add(compressed);
    }
    final start = output.length;
    for (var index = 0; index < _entries.length; index++) {
      final entry = _entries[index];
      final name = Uint8List.fromList(entry.name.codeUnits);
      final compressed = ZLibCodec(raw: true).encode(entry.data);
      final header = ByteData(46);
      header.setUint32(0, 0x02014b50, Endian.little);
      header.setUint16(4, 20, Endian.little);
      header.setUint16(6, 20, Endian.little);
      header.setUint16(8, 0, Endian.little);
      header.setUint16(10, 8, Endian.little);
      header.setUint16(12, 0, Endian.little);
      header.setUint16(14, 0, Endian.little);
      header.setUint32(16, crc32(entry.data), Endian.little);
      header.setUint32(20, compressed.length, Endian.little);
      header.setUint32(24, entry.data.length, Endian.little);
      header.setUint16(28, name.length, Endian.little);
      header.setUint16(30, 0, Endian.little);
      header.setUint16(32, 0, Endian.little);
      header.setUint16(34, 0, Endian.little);
      header.setUint16(36, 0, Endian.little);
      header.setUint32(38, 0, Endian.little);
      header.setUint32(42, offsets[index], Endian.little);
      output
        ..add(header.buffer.asUint8List())
        ..add(name);
    }
    final end = ByteData(22);
    end.setUint32(0, 0x06054b50, Endian.little);
    end.setUint16(4, 0, Endian.little);
    end.setUint16(6, 0, Endian.little);
    end.setUint16(8, _entries.length, Endian.little);
    end.setUint16(10, _entries.length, Endian.little);
    end.setUint32(12, output.length - start, Endian.little);
    end.setUint32(16, start, Endian.little);
    end.setUint16(20, 0, Endian.little);
    output.add(end.buffer.asUint8List());
    return output.toBytes();
  }
}

/// One file of the archive that is being written.
final class _ZipEntry {
  _ZipEntry(this.name, this.data);

  final String name;
  final Uint8List data;
}

/// The check of the bytes of a file of an archive.
///
/// The check is the same one that every ZIP uses: the bytes are taken apart
/// with the table of the polynomial and the remainders are put together.
int crc32(List<int> data) {
  var crc = 0xFFFFFFFF;
  for (final byte in data) {
    crc = _crcTable[(crc ^ byte) & 0xFF] ^ (crc >> 8);
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

/// The table of the check of the bytes.
final List<int> _crcTable = List<int>.generate(256, (index) {
  var value = index;
  for (var bit = 0; bit < 8; bit++) {
    value = (value & 1) != 0 ? 0xEDB88320 ^ (value >> 1) : value >> 1;
  }
  return value & 0xFFFFFFFF;
});
