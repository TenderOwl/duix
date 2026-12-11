import 'document.dart';

/// A reader of the documents of a foreign format.
///
/// The reader tells whether the bytes are of its format, so a program may
/// offer the formats it knows and let the person choose one.
abstract class DocumentImporter {
  /// The name of the format, for the menu of the program.
  String get format;

  /// Whether the bytes are of this format.
  bool canRead(List<int> bytes);

  /// The document of the bytes.
  Document read(List<int> bytes);
}

/// A writer of the documents in a foreign format.
abstract class DocumentExporter {
  /// The name of the format, for the menu of the program.
  String get format;

  /// The bytes of the document.
  List<int> write(Document document);
}

/// A format that reads the documents and writes them back.
///
/// A program that writes a format of its own makes one class, and the class
/// answers [canRead], [read] and [write].
abstract class DocumentCodec implements DocumentImporter, DocumentExporter {}
