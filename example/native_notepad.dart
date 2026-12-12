import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// A text editor like the Notepad of Windows.
///
/// The editor holds a menu bar, a field of the text and a strip of the state.
/// The menu holds the commands of the program, and the hotkeys of the commands
/// work in the window of the editor.
///
/// The document lives in the memory of the program, and the program writes it
/// to the disk when the user saves it. A document that changed since the last
/// save is marked with an asterisk in the title of the window, and the program
/// asks the user before it throws the changes away.
Future<void> main(List<String> args) async {
  final host = await SdlSkiaHost.initialize(
    diagnosticsEnabled: args.contains('--diagnostics'),
  );
  try {
    final notepad = _Notepad(host);
    final application = Application(host: host);
    notepad.bindHotkeys(application.hotkeys);
    if (args.contains('--smoke')) {
      await notepad.runSmoke(host);
    } else {
      await application.run(notepad.window);
    }
  } finally {
    host.dispose();
  }
}

/// The size of the font of the text at the zoom of a hundred percent.
const double _baseFontSize = 14;

/// The smallest zoom of the program.
const double _minZoom = 0.5;

/// The biggest zoom of the program.
const double _maxZoom = 3;

/// The family of the font of the text.
///
/// The Notepad of Windows writes the text in a monospaced font, and every
/// platform has a font of its own for it. The system falls back to the font
/// of its own when it has no font of the family.
String get _editorFontFamily {
  if (Platform.isWindows) return 'Consolas';
  if (Platform.isMacOS) return 'Menlo';
  return 'DejaVu Sans Mono';
}

/// The answer of the question about the changes of the document.
enum _Answer { save, discard, cancel }

/// The editor of the text.
final class _Notepad {
  _Notepad(this._host) {
    _editor = TextArea(fontSize: _baseFontSize, fontFamily: _editorFontFamily);
    _zoomLabel = Label(text: '100%', fontSize: 12);
    _status = StatusBar(text: 'Ln 1, Col 1', fontSize: 12)
      ..trailing = _zoomLabel;
    _newCommand = CallbackCommand(name: 'new', onExecute: _newDocument);
    _openCommand = CallbackCommand(name: 'open', onExecute: _openDocument);
    _saveCommand = CallbackCommand(name: 'save', onExecute: _saveDocument);
    _saveAsCommand = CallbackCommand(name: 'save-as', onExecute: _saveAs);
    _exitCommand = CallbackCommand(name: 'exit', onExecute: _exit);
    _undoCommand = CallbackCommand(
      name: 'undo',
      canExecute: () => _editor.canUndo,
      onExecute: () => _editor.undo(),
    );
    _redoCommand = CallbackCommand(
      name: 'redo',
      canExecute: () => _editor.canRedo,
      onExecute: () => _editor.redo(),
    );
    _cutCommand = CallbackCommand(
      name: 'cut',
      canExecute: () => !_editor.selection.isCollapsed,
      onExecute: () => _editor.cutSelection(),
    );
    _copyCommand = CallbackCommand(
      name: 'copy',
      canExecute: () => !_editor.selection.isCollapsed,
      onExecute: () => _editor.copySelection(),
    );
    _pasteCommand = CallbackCommand(
      name: 'paste',
      onExecute: () => _editor.paste(),
    );
    _deleteCommand = CallbackCommand(
      name: 'delete',
      canExecute: () => !_editor.selection.isCollapsed,
      onExecute: _deleteSelection,
    );
    _selectAllCommand = CallbackCommand(
      name: 'select-all',
      onExecute: () => _editor.selectAll(),
    );
    _timeCommand = CallbackCommand(name: 'time', onExecute: _insertTime);
    _zoomInCommand = CallbackCommand(
      name: 'zoom-in',
      onExecute: () => _setZoom(_zoom + 0.1),
    );
    _zoomOutCommand = CallbackCommand(
      name: 'zoom-out',
      onExecute: () => _setZoom(_zoom - 0.1),
    );
    _zoomResetCommand = CallbackCommand(
      name: 'zoom-reset',
      onExecute: () => _setZoom(1),
    );
    _statusCommand = CallbackCommand(
      name: 'status-bar',
      onExecute: _toggleStatus,
    );
    _aboutCommand = CallbackCommand(name: 'about', onExecute: _showAbout);

    _menu = _buildMenu();
    _window = Window(
      title: _documentTitle,
      width: 900,
      height: 640,
      content: StackPanel(
        children: [_menu, _editor..expandsVertically = true, _status],
      ),
    );

    // The buffer of the text tells the program that the text or the caret
    // moved, so the state of the program follows the document.
    _editor.buffer.addPropertyListener(_bufferChanged);
    // The program asks the user about the changes of the document before the
    // window goes away.
    _window.onCloseRequested = _closeRequested;
  }

  final SdlSkiaHost _host;

  late final Window _window;
  late final MenuBar _menu;
  late final TextArea _editor;
  late final StatusBar _status;
  late final Label _zoomLabel;

  late final Command _newCommand;
  late final Command _openCommand;
  late final Command _saveCommand;
  late final Command _saveAsCommand;
  late final Command _exitCommand;
  late final Command _undoCommand;
  late final Command _redoCommand;
  late final Command _cutCommand;
  late final Command _copyCommand;
  late final Command _pasteCommand;
  late final Command _deleteCommand;
  late final Command _selectAllCommand;
  late final Command _timeCommand;
  late final Command _zoomInCommand;
  late final Command _zoomOutCommand;
  late final Command _zoomResetCommand;
  late final Command _statusCommand;
  late final Command _aboutCommand;

  /// The file of the document, if the document has one.
  String? _path;

  /// The encoding of the file of the document.
  String _encoding = 'utf-8';

  /// Whether the document changed since the last save.
  bool _isDirty = false;

  /// Whether the program changes the text of the document itself.
  bool _isLoading = false;

  /// The zoom of the text.
  double _zoom = 1;

  /// The window of the editor.
  Window get window => _window;

  /// The title of the window.
  ///
  /// The name of the file stands in the title, and the asterisk in front of it
  /// says that the document changed since the last save.
  String get _documentTitle {
    final path = _path;
    final name = path == null ? 'Untitled' : path.split(RegExp(r'[/\\]')).last;
    return '${_isDirty ? '*' : ''}$name — Notepad';
  }

  /// Binds the hotkeys of the commands of the program.
  ///
  /// The hotkeys live in the registry of the application, so they work in
  /// every window of the program.
  void bindHotkeys(HotkeyRegistry hotkeys) {
    hotkeys.bind(Hotkey.parse('Ctrl+N'), _newCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+O'), _openCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+S'), _saveCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+Shift+S'), _saveAsCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+Q'), _exitCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+Z'), _undoCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+Y'), _redoCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+X'), _cutCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+C'), _copyCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+V'), _pasteCommand);
    hotkeys.bind(Hotkey.parse('Delete'), _deleteCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+A'), _selectAllCommand);
    hotkeys.bind(Hotkey.parse('F5'), _timeCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+='), _zoomInCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+-'), _zoomOutCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+0'), _zoomResetCommand);
  }

  /// Builds the menu bar of the program.
  MenuBar _buildMenu() {
    final file = MenuBarItem(
      text: 'File',
      hotkey: Hotkey.parse('Alt+F'),
      menu: Menu(
        items: [
          MenuItem(text: 'New', command: _newCommand),
          MenuItem(text: 'Open...', command: _openCommand),
          MenuItem(text: 'Save', command: _saveCommand),
          MenuItem(text: 'Save as...', command: _saveAsCommand),
          MenuItem(isSeparator: true),
          MenuItem(text: 'Exit', command: _exitCommand),
        ],
      ),
    );
    final edit = MenuBarItem(
      text: 'Edit',
      hotkey: Hotkey.parse('Alt+E'),
      menu: Menu(
        items: [
          MenuItem(text: 'Undo', command: _undoCommand),
          MenuItem(text: 'Redo', command: _redoCommand),
          MenuItem(isSeparator: true),
          MenuItem(text: 'Cut', command: _cutCommand),
          MenuItem(text: 'Copy', command: _copyCommand),
          MenuItem(text: 'Paste', command: _pasteCommand),
          MenuItem(text: 'Delete', command: _deleteCommand),
          MenuItem(isSeparator: true),
          MenuItem(text: 'Select all', command: _selectAllCommand),
          MenuItem(text: 'Time/Date', command: _timeCommand),
        ],
      ),
    );
    final format = MenuBarItem(
      text: 'Format',
      hotkey: Hotkey.parse('Alt+O'),
      menu: Menu(
        items: [
          MenuItem(text: 'Zoom in', command: _zoomInCommand),
          MenuItem(text: 'Zoom out', command: _zoomOutCommand),
          MenuItem(text: 'Restore default zoom', command: _zoomResetCommand),
        ],
      ),
    );
    final view = MenuBarItem(
      text: 'View',
      hotkey: Hotkey.parse('Alt+V'),
      menu: Menu(
        items: [
          MenuItem(
            text: 'Status bar',
            command: _statusCommand,
            isCheckable: true,
            isChecked: true,
          ),
        ],
      ),
    );
    final help = MenuBarItem(
      text: 'Help',
      hotkey: Hotkey.parse('Alt+H'),
      menu: Menu(
        items: [MenuItem(text: 'About Notepad', command: _aboutCommand)],
      ),
    );
    return MenuBar(items: [file, edit, format, view, help]);
  }

  /// The text of the document changed or the caret moved.
  void _bufferChanged(PropertyChangedEvent event) {
    if (event.property == TextBuffer.textProperty && !_isLoading) {
      _setDirty(true);
    }
    _updatePosition();
    // The state of the commands of the text follows the document.
    for (final command in [
      _undoCommand,
      _redoCommand,
      _cutCommand,
      _copyCommand,
      _deleteCommand,
    ]) {
      command.notifyChanged();
    }
  }

  /// Marks the document as changed or as saved.
  void _setDirty(bool value) {
    if (_isDirty == value) return;
    _isDirty = value;
    _window.title = _documentTitle;
  }

  /// Puts the place of the caret into the strip of the state.
  void _updatePosition() {
    final text = _editor.text;
    final offset = _editor.caretOffset.clamp(0, text.length);
    final before = text.substring(0, offset);
    final line = '\\n'.allMatches(before).length + 1;
    final column = offset - before.lastIndexOf('\\n');
    _status.text = 'Ln $line, Col $column';
  }

  /// Changes the zoom of the text.
  void _setZoom(double value) {
    final zoom = value.clamp(_minZoom, _maxZoom).toDouble();
    if (zoom == _zoom) return;
    _zoom = zoom;
    _editor.fontSize = _baseFontSize * zoom;
    _zoomLabel.text = '${(zoom * 100).round()}%';
  }

  /// Shows the strip of the state or takes it away.
  void _toggleStatus() {
    _status.isVisible = !_status.isVisible;
  }

  /// Takes the selected text away.
  void _deleteSelection() {
    final selection = _editor.selection;
    if (selection.isCollapsed) return;
    _editor.insertText('');
  }

  /// Puts the time and the date into the text.
  void _insertTime() {
    final now = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    _editor.insertText(
      '${two(now.hour)}:${two(now.minute)} ${two(now.day)}/'
      '${two(now.month)}/${now.year}',
    );
  }

  /// Asks the user about the changes of the document.
  ///
  /// The question stands only when the document changed since the last save.
  /// The answer says whether the program saves the changes, throws them away or
  /// leaves the document as it is.
  Future<_Answer> _askAboutChanges() async {
    final box = MessageBox(
      title: 'Notepad',
      message: 'Do you want to save the changes to $_documentName?',
      buttons: const [DialogResult.yes, DialogResult.no, DialogResult.cancel],
    );
    final result = await box.show(window: _window);
    return switch (result) {
      DialogResult.yes => _Answer.save,
      DialogResult.no => _Answer.discard,
      _ => _Answer.cancel,
    };
  }

  /// The name of the document as the question of it tells it.
  String get _documentName {
    final path = _path;
    if (path == null) return 'Untitled';
    return path.split(RegExp(r'[/\\]')).last;
  }

  /// The window asks the program before it closes.
  ///
  /// The window stays open while the program asks the user about the changes
  /// of the document, and it closes when the program lets it.
  bool _closeRequested(Window window) {
    if (!_isDirty) return true;
    _confirmChanges(close: true);
    return false;
  }

  /// Asks the user about the changes of the document and acts on the answer.
  ///
  /// The method returns whether the program may go on: the changes that were
  /// not saved stop the program when the user keeps them.
  Future<bool> _confirmChanges({bool close = false}) async {
    if (!_isDirty) return true;
    final answer = await _askAboutChanges();
    if (answer == _Answer.cancel) return false;
    if (answer == _Answer.save) {
      final saved = await _saveDocument();
      if (!saved) return false;
    }
    _setDirty(false);
    if (close) _window.close();
    return true;
  }

  /// Puts a new document into the editor.
  Future<void> _newDocument() async {
    if (!await _confirmChanges()) return;
    _isLoading = true;
    try {
      _editor.text = '';
      _editor.moveCaret(0);
    } finally {
      _isLoading = false;
    }
    _path = null;
    _encoding = 'utf-8';
    _setDirty(false);
    _editor.focus();
  }

  /// Opens a file of the system in the editor.
  Future<void> _openDocument() async {
    if (!await _confirmChanges()) return;
    final dialog = FileDialog(_host)
      ..title = 'Open'
      ..filters = const [
        FileDialogFilter(name: 'Text documents (*.txt)', extensions: ['txt']),
        FileDialogFilter(name: 'All files (*.*)', extensions: ['*']),
      ];
    final path = await dialog.showOpen(_window);
    if (path == null) return;
    await _openFile(path);
  }

  /// Reads the file and puts its text into the editor.
  Future<void> _openFile(String path) async {
    try {
      final bytes = await File(path).readAsBytes();
      final content = _decode(bytes);
      _isLoading = true;
      try {
        _editor.text = content.text;
        _editor.moveCaret(0);
      } finally {
        _isLoading = false;
      }
      _path = path;
      _encoding = content.encoding;
      _setDirty(false);
      _updatePosition();
      _editor.focus();
    } on FileSystemException catch (error) {
      await _showError('Cannot open the file.', error.message);
    }
  }

  /// Writes the document into the file of it.
  Future<bool> _saveDocument() async {
    final path = _path;
    if (path == null) {
      await _saveAs();
      return _path != null;
    }
    return _saveTo(path);
  }

  /// Asks the system for the name of the file and writes the document into it.
  Future<void> _saveAs() async {
    final dialog = FileDialog(_host)
      ..title = 'Save as'
      ..defaultName = _documentName
      ..filters = const [
        FileDialogFilter(name: 'Text documents (*.txt)', extensions: ['txt']),
        FileDialogFilter(name: 'All files (*.*)', extensions: ['*']),
      ];
    final path = await dialog.showSave(_window);
    if (path == null) return;
    await _saveTo(path);
  }

  /// Writes the document into the file and remembers the file.
  Future<bool> _saveTo(String path) async {
    try {
      await File(path).writeAsBytes(_encode(_editor.text));
    } on FileSystemException catch (error) {
      await _showError('Cannot save the file.', error.message);
      return false;
    }
    _path = path;
    _setDirty(false);
    _window.title = _documentTitle;
    return true;
  }

  /// The text of the bytes of a file and the encoding of them.
  ///
  /// A file of Windows may be written in UTF-8 with a mark at the start or in
  /// UTF-16, and the editor keeps the encoding of the file, so a file that is
  /// saved again looks the same.
  ({String text, String encoding}) _decode(List<int> bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      return (
        text: utf8.decode(bytes.sublist(3), allowMalformed: true),
        encoding: 'utf-8-sig',
      );
    }
    if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
      return (
        text: _decodeUtf16(bytes, 2, littleEndian: true),
        encoding: 'utf-16le',
      );
    }
    if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
      return (
        text: _decodeUtf16(bytes, 2, littleEndian: false),
        encoding: 'utf-16be',
      );
    }
    return (text: utf8.decode(bytes, allowMalformed: true), encoding: 'utf-8');
  }

  /// The bytes of the text in the encoding of the file.
  List<int> _encode(String text) {
    switch (_encoding) {
      case 'utf-8-sig':
        return [0xEF, 0xBB, 0xBF, ...utf8.encode(text)];
      case 'utf-16le':
        return _encodeUtf16(text, littleEndian: true);
      case 'utf-16be':
        return _encodeUtf16(text, littleEndian: false);
      default:
        return utf8.encode(text);
    }
  }

  /// The text of the bytes of a file in UTF-16.
  String _decodeUtf16(
    List<int> bytes,
    int start, {
    required bool littleEndian,
  }) {
    final units = <int>[];
    for (var index = start; index + 1 < bytes.length; index += 2) {
      units.add(
        littleEndian
            ? bytes[index] | (bytes[index + 1] << 8)
            : (bytes[index] << 8) | bytes[index + 1],
      );
    }
    return String.fromCharCodes(units);
  }

  /// The bytes of the text in UTF-16.
  List<int> _encodeUtf16(String text, {required bool littleEndian}) {
    final bytes = <int>[];
    for (final unit in text.codeUnits) {
      if (littleEndian) {
        bytes
          ..add(unit & 0xFF)
          ..add((unit >> 8) & 0xFF);
      } else {
        bytes
          ..add((unit >> 8) & 0xFF)
          ..add(unit & 0xFF);
      }
    }
    return bytes;
  }

  /// Shows the question about the program.
  Future<void> _showAbout() async {
    final box = MessageBox(
      title: 'About Notepad',
      message:
          'A text editor built with DUI.\n'
          'The menu holds the commands, and the hotkeys of them work in the '
          'window.',
    );
    await box.show(window: _window);
  }

  /// Shows the question about a failure of the program.
  Future<void> _showError(String title, String message) async {
    final box = MessageBox(title: 'Notepad', message: '$title\n$message');
    await box.show(window: _window);
  }

  /// Closes the window of the editor.
  void _exit() => _window.close();

  /// Checks the program without a user.
  ///
  /// The check writes a file, reads it back, and looks at the state of the
  /// program: the asterisk of the title, the place of the caret in the strip of
  /// the state and the zoom of the text.
  Future<void> runSmoke(SdlSkiaHost host) async {
    await host.showWindow(_window);
    _window.updateLayout();

    // The text of the document changes, so the title carries the asterisk.
    _editor.text = 'The text of the document.';
    _window.updateLayout();
    if (!_window.title.startsWith('*')) {
      throw StateError('The title of the window did not mark the change.');
    }
    if (!_status.text.startsWith('Ln 1, Col')) {
      throw StateError('The strip of the state did not show the place.');
    }

    // The change can be taken back.
    _editor.undo();
    if (_editor.text.isNotEmpty) {
      throw StateError('The change of the text was not taken back.');
    }
    _editor.redo();
    if (_editor.text != 'The text of the document.') {
      throw StateError('The change of the text was not returned.');
    }

    // The zoom changes the size of the font of the text.
    _setZoom(1.5);
    if (_editor.fontSize != _baseFontSize * 1.5) {
      throw StateError('The zoom did not change the size of the font.');
    }
    _setZoom(1);

    // The document is written into a file and read back.
    final file = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}dui_notepad.txt',
    );
    await _saveTo(file.path);
    if (!file.existsSync()) {
      throw StateError('The document was not written into the file.');
    }
    if (_window.title.startsWith('*')) {
      throw StateError('The title of the window did not mark the save.');
    }
    _editor.text = '';
    await _openFile(file.path);
    if (_editor.text != 'The text of the document.') {
      throw StateError('The file did not give its text back.');
    }

    // The window stays open while the document has changes that are not
    // saved, and it closes when the document is saved.
    _editor.text = 'A change that is not saved.';
    if (_window.close()) {
      throw StateError('The window closed with changes that are not saved.');
    }
    _setDirty(false);
    if (!_window.close()) {
      throw StateError('The window did not close with a saved document.');
    }

    for (var frame = 0; frame < 3 && host.isOpen(_window); frame++) {
      host.pumpEvents();
      host.presentWindow(_window);
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    print('Native Notepad smoke passed: the document is written and read.');
  }
}
