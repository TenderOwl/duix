import 'window.dart';

final class FileDialogFilter {
  const FileDialogFilter({required this.name, required this.extensions});

  final String name;
  final List<String> extensions;
}

/// Backend contract for system file dialogs.
abstract interface class FileDialogHandler {
  Future<String?> showOpenFileDialog(
    Window? parent, {
    String? title,
    String? initialDirectory,
    List<FileDialogFilter> filters,
  });

  Future<String?> showSaveFileDialog(
    Window? parent, {
    String? title,
    String? initialDirectory,
    String? defaultName,
    List<FileDialogFilter> filters,
  });
}

/// A reusable system file dialog, optionally owned by a [Window].
final class FileDialog {
  FileDialog(this._handler);

  final FileDialogHandler _handler;
  String? title;
  String? initialDirectory;
  List<FileDialogFilter> filters = const [];

  /// The name of the file that the save dialog opens with.
  String? defaultName;

  Future<String?> showOpen([Window? parent]) => _handler.showOpenFileDialog(
    parent,
    title: title,
    initialDirectory: initialDirectory,
    filters: filters,
  );

  /// Shows the save dialog of the system and returns the path of the file
  /// that the user chose.
  ///
  /// The result is null when the user closed the dialog without choosing a
  /// file.
  Future<String?> showSave([Window? parent]) => _handler.showSaveFileDialog(
    parent,
    title: title,
    initialDirectory: initialDirectory,
    defaultName: defaultName,
    filters: filters,
  );
}
