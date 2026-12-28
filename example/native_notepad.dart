import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:duix/dui.dart';
import 'package:duix/icons.dart';
import 'package:duix/native.dart';
import 'package:duix_inspector/duix_inspector.dart';

/// A text editor like the Notepad of Windows.
///
/// The editor holds a menu bar, a strip of the open documents, a field of the
/// text and a strip of the state. The menu holds the commands of the program,
/// and the hotkeys of the commands work in the window of the editor.
///
/// Every document lives in its own tab: the strip of the tabs opens a new
/// document and closes the one that is not needed. The document lives in the
/// memory of the program, and the program writes it to the disk when the user
/// saves it. A document that changed since the last save is marked with an
/// asterisk in its tab, and the program asks the user before it throws the
/// changes away.
///
/// The flag `--inspector` turns the inspector of the window on and opens its
/// window over the tree of the editor; the hotkey F12 closes it and opens it
/// again. The program runs without the inspector unless the flag is there.
Future<void> main(List<String> args) async {
  final host = await SdlSkiaHost.initialize(
    diagnosticsEnabled: args.contains('--diagnostics'),
  );
  try {
    final notepad = _Notepad(host);
    final application = Application(host: host);
    notepad.bindHotkeys(application.hotkeys);
    // inspector:begin
    // The inspector is a tool of the development, so a release runs without
    // it: the flag turns it on and opens its window over the tree of the
    // editor, and the hotkey F12 closes the window and opens it again. The
    // window of the editor has to stand before the window of the inspector
    // opens, so the inspector becomes a child of it. The inspector is a
    // package of its own that does not travel with the toolkit, so the tools
    // of the package take the block between the marks away when they assemble
    // the folder that is published.
    if (args.contains('--inspector')) {
      final inspector = Inspector(
        target: notepad.window,
        application: application,
      );
      Future<void> openWhenShown() async {
        while (!notepad.window.isOpen) {
          await Future<void>.delayed(const Duration(milliseconds: 16));
        }
        await inspector.open();
      }

      unawaited(openWhenShown());
    }
    // inspector:end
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

/// The answer of the question about the changes of the document.
enum _Answer { save, discard, cancel }

/// The side of a button of the chrome when the theme names no size.
const double _chromeButtonSize = 26;

/// The side of the button that opens a new document.
const double _newButtonSize = 24;

/// The size of the glyph of a button of the toolbar.
const double _toolbarGlyphSize = 16;

/// The size of the glyph of the button that opens a new document.
const double _newButtonGlyphSize = 11;

/// The size of the font of the captions of the chrome when the theme names no
/// size.
const double _captionSize = 11.5;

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

/// One open document of the editor.
///
/// The document keeps the control of its text, so every document has its own
/// caret, its own choice, its own history of the changes and its own styles.
/// The document has a page of its own in the view of the editor, and the page
/// shows the control of the text.
final class _Document {
  _Document({this.path, this.encoding = 'utf-8', this.lineEnding = '\n'}) {
    editor.expandsVertically = true;
    page = TabPage(title: name, isClosable: true, content: editor);
  }

  /// The control of the text of the document.
  ///
  /// The control shows the document of the text, so the text stays a plain
  /// text and the styles of the pieces of it live in the document. The text
  /// keeps away from the edges of the canvas, so it has room to breathe.
  final TextView editor = TextView(
    fontSize: _baseFontSize,
    fontFamily: _editorFontFamily,
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
  );

  /// The page of the document in the view of the editor.
  ///
  /// The page holds the control of the text, and the title of the page is the
  /// name of the document with the mark of the changes that are not saved.
  late final TabPage page;

  /// The file of the document, if the document has one.
  String? path;

  /// The encoding of the file of the document.
  String encoding;

  /// The ending of the lines of the file of the document.
  String lineEnding;

  /// Whether the document changed since the last save.
  bool isDirty = false;

  /// Whether the program changes the text of the document itself.
  bool isLoading = false;

  /// The name of the document as the tab and the title of the window show it.
  String get name {
    final path = this.path;
    if (path == null) return 'Untitled';
    return path.split(RegExp(r'[/\\]')).last;
  }

  /// The name of the document with the mark of the changes that are not saved.
  String get tabTitle => isDirty ? '*$name' : name;
}

/// The editor of the text.
final class _Notepad {
  _Notepad(this._host) {
    _newCommand = CallbackCommand(name: 'new', onExecute: _newDocument);
    _openCommand = CallbackCommand(name: 'open', onExecute: _openDocument);
    _saveCommand = CallbackCommand(
      name: 'save',
      canExecute: () => _activeDocument != null,
      onExecute: _saveDocument,
    );
    _saveAsCommand = CallbackCommand(
      name: 'save-as',
      canExecute: () => _activeDocument != null,
      onExecute: _saveAs,
    );
    _closeCommand = CallbackCommand(
      name: 'close',
      canExecute: () => _activeDocument != null,
      onExecute: _closeDocument,
    );
    _exitCommand = CallbackCommand(name: 'exit', onExecute: _exit);
    _undoCommand = CallbackCommand(
      name: 'undo',
      canExecute: () => _canUndo,
      onExecute: () => _active.editor.document.undo(),
    );
    _redoCommand = CallbackCommand(
      name: 'redo',
      canExecute: () => _canRedo,
      onExecute: () => _active.editor.document.redo(),
    );
    _cutCommand = CallbackCommand(
      name: 'cut',
      canExecute: () => _hasSelection,
      onExecute: () => _active.editor.cutSelection(),
    );
    _copyCommand = CallbackCommand(
      name: 'copy',
      canExecute: () => _hasSelection,
      onExecute: () => _active.editor.copySelection(),
    );
    _pasteCommand = CallbackCommand(
      name: 'paste',
      canExecute: () => _activeDocument != null,
      onExecute: () => _active.editor.paste(),
    );
    _deleteCommand = CallbackCommand(
      name: 'delete',
      canExecute: () => _hasSelection,
      onExecute: _deleteSelection,
    );
    _selectAllCommand = CallbackCommand(
      name: 'select-all',
      canExecute: () => _activeDocument != null,
      onExecute: () => _active.editor.buffer.selectAll(),
    );
    _boldCommand = CallbackCommand(
      name: 'bold',
      canExecute: () => _activeDocument != null,
      onExecute: () => _active.editor.toggleBold(),
    );
    _italicCommand = CallbackCommand(
      name: 'italic',
      canExecute: () => _activeDocument != null,
      onExecute: () => _active.editor.toggleItalic(),
    );
    _underlineCommand = CallbackCommand(
      name: 'underline',
      canExecute: () => _activeDocument != null,
      onExecute: () => _active.editor.toggleUnderline(),
    );
    _strikethroughCommand = CallbackCommand(
      name: 'strikethrough',
      canExecute: () => _activeDocument != null,
      onExecute: () => _active.editor.toggleStrikethrough(),
    );
    _timeCommand = CallbackCommand(
      name: 'time',
      canExecute: () => _activeDocument != null,
      onExecute: _insertTime,
    );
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
    _nextDocumentCommand = CallbackCommand(
      name: 'next-document',
      onExecute: _nextDocument,
    );

    _view = TabView()..onClosePage = _confirmClose;
    _view.addChangedListener(_pageChanged);
    _newButton = _ghostButton(
      icon: 'plus',
      iconSize: _newButtonGlyphSize,
      size: _newButtonSize,
      onClick: _newDocument,
    )..margin = const EdgeInsets.only(left: 4);
    // The button that opens a document stands in the strip of the tabs, next
    // to the last tab and as high as the strip.
    _bar = TabBar(view: _view)..trailing = _newButton;
    _emptyState = _buildEmptyState();
    _boldButton = _formatButton('text-b', _boldCommand);
    _italicButton = _formatButton('text-italic', _italicCommand);
    _underlineButton = _formatButton('text-underline', _underlineCommand);
    _strikethroughButton = _formatButton(
      'text-strikethrough',
      _strikethroughCommand,
    );
    _editorHost = StackPanel(children: [_emptyState, _view]);
    _countLabel = Label(text: '0 characters', ellipsize: Ellipsize.end);
    _typeLabel = Label(text: 'Plain text', ellipsize: Ellipsize.end);
    _zoomLabel = Label(text: '100%', ellipsize: Ellipsize.end);
    _lineEndingLabel = Label(text: 'LF', ellipsize: Ellipsize.end);
    _encodingLabel = Label(text: 'UTF-8', ellipsize: Ellipsize.end);
    _statusRight = StackPanel(
      orientation: Orientation.horizontal,
      spacing: 16,
      children: [
        _countLabel,
        _typeLabel,
        _zoomLabel,
        _lineEndingLabel,
        _encodingLabel,
      ],
    );
    _status = StatusBar(text: 'Ln 1, Col 1')..trailing = _statusRight;
    _menu = _buildMenu();
    _titleLabel = Label(text: 'Notepad', ellipsize: Ellipsize.end);
    // The title bar of the window holds the titles of the menus, the name of
    // the document that stands in front and the tools of the text, and the
    // buttons of the window stand at its right edge.
    _header = HeaderBar(
      start: [_menu],
      center: _titleLabel,
      end: [_boldButton, _italicButton, _underlineButton, _strikethroughButton],
    );
    _window = Window(
      title: 'Notepad',
      width: 900,
      height: 640,
      content: StackPanel(
        children: [
          _header,
          _bar,
          // The toolbar and the canvas of the document are told apart with a
          // hairline: the canvas is the white surface of the window.
          Separator(),
          _editorHost..expandsVertically = true,
          _status,
        ],
      ),
      // The theme of the window paints the controls of the editor and the
      // dialogs of it, so the questions of the program look like the rest of
      // the window.
    );
    // The buttons of the chrome show the glyphs of the set of the icons.
    _window.iconTheme.addAll(phosphorIcons);
    _applyChrome();

    // The window draws its own title bar, so the frame of the system comes
    // off, and the border of the window resizes it while the frame is gone.
    _window
      ..hasSystemFrame = false
      ..resizeBorder = 6;

    // The program asks the user about the changes of the documents before the
    // window goes away.
    _window.onCloseRequested = _closeRequested;
    _addDocument();
  }

  final SdlSkiaHost _host;

  /// The fill of a button of the chrome that rests on the window.
  ///
  /// A button of a toolbar is a ghost at rest: it keeps the color of the
  /// window and takes a plate only under the pointer. The theme of the window
  /// names the color of that plate, and this is the plate of a theme that
  /// names none.
  StateValue<Color> _quietFill = const StateValue<Color>(
    normal: Color(0x00000000),
    hovered: Color(0x14000000),
    pressed: Color(0x1F000000),
    disabled: Color(0x00000000),
  );

  /// The fill of a button of the chrome that stands out of the window.
  ///
  /// The fill tells the user which styles stand at the chosen text, so the
  /// button of a style that is on stands out of the rest. The theme of the
  /// window names the accent the plate is made of.
  StateValue<Color> _activeFill = const StateValue<Color>(
    normal: Color(0x1F3584E4),
    hovered: Color(0x293584E4),
    pressed: Color(0x333584E4),
    disabled: Color(0x1F3584E4),
  );

  /// The line around a button of the chrome that is on.
  ///
  /// A button of a toolbar has no line at rest: the line comes with the state
  /// of the button that is on.
  StateValue<Color> _activeBorder = StateValue.constant(
    const Color(0x663584E4),
  );

  /// The line around a button of the chrome that rests.
  final StateValue<Color> _quietBorder = StateValue.constant(Color.transparent);

  late final Window _window;
  late final MenuBar _menu;
  late final HeaderBar _header;
  late final Label _titleLabel;
  late final TabBar _bar;
  late final TabView _view;
  late final Button _newButton;
  late final StackPanel _emptyState;
  late final Button _boldButton;
  late final Button _italicButton;
  late final Button _underlineButton;
  late final Button _strikethroughButton;
  late final StackPanel _editorHost;
  late final StatusBar _status;
  late final StackPanel _statusRight;
  late final Label _countLabel;
  late final Label _typeLabel;
  late final Label _zoomLabel;
  late final Label _lineEndingLabel;
  late final Label _encodingLabel;

  late final Command _newCommand;
  late final Command _openCommand;
  late final Command _saveCommand;
  late final Command _saveAsCommand;
  late final Command _closeCommand;
  late final Command _exitCommand;
  late final Command _undoCommand;
  late final Command _redoCommand;
  late final Command _cutCommand;
  late final Command _copyCommand;
  late final Command _pasteCommand;
  late final Command _deleteCommand;
  late final Command _selectAllCommand;
  late final Command _boldCommand;
  late final Command _italicCommand;
  late final Command _underlineCommand;
  late final Command _strikethroughCommand;
  late final Command _timeCommand;
  late final Command _zoomInCommand;
  late final Command _zoomOutCommand;
  late final Command _zoomResetCommand;
  late final Command _statusCommand;
  late final Command _aboutCommand;
  late final Command _nextDocumentCommand;

  /// The open documents of the editor.
  final List<_Document> _documents = [];

  /// The zoom of the text.
  double _zoom = 1;

  /// The window of the editor.
  Window get window => _window;

  /// The names of the open documents as the strip of the tabs shows them.
  List<String> get documentNames =>
      _view.pages.map((page) => page.title).toList();

  /// The document that the program works with.
  ///
  /// The document is the one of the chosen page of the view, so the program
  /// and the strip of the tabs always agree.
  _Document? get _activeDocument => _documentOf(_view.selectedPage);

  /// The document that the program works with.
  _Document get _active {
    final document = _activeDocument;
    if (document == null) {
      throw StateError('The editor has no document.');
    }
    return document;
  }

  /// Whether the last change of the text can be taken back.
  bool get _canUndo => _activeDocument?.editor.document.canUndo ?? false;

  /// Whether the last change that was taken back can be returned.
  bool get _canRedo => _activeDocument?.editor.document.canRedo ?? false;

  /// Whether the text of the document has a choice.
  bool get _hasSelection =>
      _activeDocument?.editor.selection.isCollapsed == false;

  /// Binds the hotkeys of the commands of the program.
  ///
  /// The hotkeys live in the registry of the application, so they work in
  /// every window of the program.
  void bindHotkeys(HotkeyRegistry hotkeys) {
    hotkeys.bind(Hotkey.parse('Ctrl+N'), _newCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+O'), _openCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+S'), _saveCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+Shift+S'), _saveAsCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+W'), _closeCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+Q'), _exitCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+Tab'), _nextDocumentCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+Z'), _undoCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+Y'), _redoCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+X'), _cutCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+C'), _copyCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+V'), _pasteCommand);
    hotkeys.bind(Hotkey.parse('Delete'), _deleteCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+A'), _selectAllCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+B'), _boldCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+I'), _italicCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+U'), _underlineCommand);
    hotkeys.bind(Hotkey.parse('Ctrl+Shift+X'), _strikethroughCommand);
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
          MenuItem(text: 'Close tab', command: _closeCommand),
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
          MenuItem(text: 'Bold', command: _boldCommand),
          MenuItem(text: 'Italic', command: _italicCommand),
          MenuItem(text: 'Underline', command: _underlineCommand),
          MenuItem(text: 'Strikethrough', command: _strikethroughCommand),
          MenuItem(isSeparator: true),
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
          MenuItem(text: 'Next document', command: _nextDocumentCommand),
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

  /// Adds a document to the editor and shows it.
  ///
  /// The document keeps the field of its text, so the caret, the choice and
  /// the history of the changes stay with it. The document gets a page of its
  /// own in the view of the editor.
  void _addDocument({
    String? path,
    String encoding = 'utf-8',
    String lineEnding = '\n',
    String text = '',
  }) {
    final document = _Document(
      path: path,
      encoding: encoding,
      lineEnding: lineEnding,
    );
    document.editor.fontSize = _baseFontSize * _zoom;
    document.isLoading = true;
    try {
      document.editor.buffer.text = text;
      document.editor.buffer.moveCaret(0);
    } finally {
      document.isLoading = false;
    }
    document.editor.buffer.addPropertyListener(
      (event) => _documentChanged(document, event),
    );
    // The styles of the pieces of the text live in the document of the
    // control, so the panel of the styles hears about them from there.
    document.editor.document.addPropertyListener((event) {
      if (event.property == Document.rangesProperty ||
          event.property == Document.tagsProperty) {
        _updateFormatBar();
      }
    });
    _documents.add(document);
    _view.addPage(document.page);
    _showDocument(_documents.length - 1);
    _updateEmptyState();
  }

  /// Shows the document at the given place.
  void _showDocument(int index) {
    if (index < 0 || index >= _documents.length) return;
    _view.selectedPage = _documents[index].page;
  }

  /// The choice of the view changed.
  ///
  /// The editor follows the choice of the view: the title of the window, the
  /// strip of the state and the commands of the program follow the document
  /// that is in front.
  void _pageChanged(TabView view, TabPage? oldPage, TabPage? newPage) {
    _updateTitle();
    _updateStatus();
    _updateCommands();
    _documentOf(newPage)?.editor.focus();
  }

  /// The document of the page.
  _Document? _documentOf(TabPage? page) {
    if (page == null) return null;
    for (final document in _documents) {
      if (identical(document.page, page)) return document;
    }
    return null;
  }

  /// The empty state of the editor.
  ///
  /// The state stands in the place of the text when no document is open: it
  /// tells the user that the editor waits for a document.
  StackPanel _buildEmptyState() {
    final state =
        StackPanel(
            spacing: 8,
            children: [
              Label(text: 'No document is open', fontSize: 16)
                ..alignment = TextAlignment.center,
              Label(text: 'Ctrl+N opens a new one.', fontSize: 12)
                ..alignment = TextAlignment.center,
            ],
          )
          ..verticalAlignment = VerticalAlignment.center
          ..expandsVertically = true;
    return state;
  }

  /// Shows the empty state or the view of the documents.
  void _updateEmptyState() {
    final isEmpty = _documents.isEmpty;
    _emptyState.isVisible = isEmpty;
    _view.isVisible = !isEmpty;
  }

  /// Shows the next document of the editor.
  void _nextDocument() {
    if (_documents.length < 2) return;
    final index = _view.selectedIndex;
    _view.selectedPage = _documents[(index + 1) % _documents.length].page;
  }

  /// Makes a button of the chrome of the window: a ghost button.
  ///
  /// A button of a toolbar has no body at rest: no fill, no line and no
  /// shadow. It takes a plate under the pointer, and a plate with a line
  /// while it stands on. The button shows a glyph of the set of the icons
  /// instead of a letter of a font, so the glyph is a picture that stands in
  /// the middle of the square of the button on both axes.
  Button _ghostButton({
    required String icon,
    required double iconSize,
    double size = _chromeButtonSize,
    void Function()? onClick,
    Command? command,
  }) {
    final button = Button(
      icon: icon,
      iconSize: iconSize,
      onClick: onClick,
      command: command,
    );
    button
      ..padding = EdgeInsets.zero
      ..minWidth = size
      ..maxWidth = size
      ..minHeight = size
      ..maxHeight = size;
    _rest(button);
    return button;
  }

  /// Puts a button of the chrome into the state of a button that rests.
  ///
  /// The values that equal the defaults of the properties are written as
  /// explicit local values: a value that equals the default of its property
  /// leaves no local value behind, and the style of the theme would win over
  /// the button of the program then.
  void _rest(Button button) {
    button
      ..setLocalValue(Button.backgroundProperty, _quietFill)
      ..setLocalValue(
        Button.lookProperty,
        StateValue.constant(const ControlLook()),
      )
      ..setLocalValue(Button.borderColorProperty, _quietBorder)
      ..setLocalValue(Button.borderBottomColorProperty, _quietBorder)
      ..setLocalValue(Button.borderWidthProperty, 0.0);
  }

  /// Makes a button of the panel of the styles.
  ///
  /// The button runs the command of the style, and the program shows the state
  /// of the style in the fill of the button.
  Button _formatButton(String icon, Command command) =>
      _ghostButton(icon: icon, iconSize: _toolbarGlyphSize, command: command);

  /// Takes the metrics and the colors of the chrome from the theme of the
  /// window.
  ///
  /// The theme names the size of a button of a toolbar, the size of the font
  /// of the captions and the colors of the plates of the buttons, so the
  /// strips of the window keep the look of the theme the program runs with.
  void _applyChrome() {
    final theme = _window.theme ?? tactileLightTheme;
    final size =
        theme.token(tactileToolbarButtonSizeToken) ?? _chromeButtonSize;
    final caption = theme.token(tactileCaptionSizeToken) ?? _captionSize;
    final secondary = theme.token(tactileTextSecondaryToken);
    final hover = theme.token(tactileControlHoverToken);
    final accent = theme.token(tactileAccentToken);

    if (hover != null) {
      _quietFill = StateValue<Color>(
        normal: Color.transparent,
        hovered: hover,
        pressed: hover.withAlpha(_pressedAlpha(hover)),
        disabled: Color.transparent,
      );
    }
    if (accent != null) {
      _activeFill = StateValue<Color>(
        normal: accent.withAlpha(0x1F),
        hovered: accent.withAlpha(0x29),
        pressed: accent.withAlpha(0x33),
        disabled: accent.withAlpha(0x1F),
      );
      _activeBorder = StateValue.constant(accent.withAlpha(0x66));
    }

    for (final button in [
      _boldButton,
      _italicButton,
      _underlineButton,
      _strikethroughButton,
    ]) {
      button
        ..minWidth = size
        ..maxWidth = size
        ..minHeight = size
        ..maxHeight = size;
      // Every button of the chrome rests: the state of a style comes back
      // with the choice of the text.
      _rest(button);
    }
    // The button that opens a document keeps the square of its own, so it
    // stays smaller than the buttons of the styles.
    _rest(_newButton);

    // The digits of the bar of the state keep one width, so the bar does not
    // jump while the caret moves.
    _status
      ..fontSize = caption
      ..fontFamily = _editorFontFamily;
    for (final label in [
      _countLabel,
      _typeLabel,
      _zoomLabel,
      _lineEndingLabel,
      _encodingLabel,
    ]) {
      label
        ..fontSize = caption
        ..fontFamily = _editorFontFamily;
      if (secondary != null) label.color = StateValue.constant(secondary);
    }
  }

  /// The alpha of the plate of a ghost button under a pressed pointer.
  ///
  /// The plate of the theme is made for the pointer that rests over it, and a
  /// press makes it a little denser, so the press is seen without a second
  /// color.
  static int _pressedAlpha(Color hover) {
    final alpha = (hover.alpha * 1.6).round();
    return alpha > 255 ? 255 : alpha;
  }

  /// Puts the name of the document into the title of its tab.
  ///
  /// The name of a document that changed carries the mark of the changes that
  /// are not saved, and the tab of the document shows it.
  void _updateTabTitle(_Document document) {
    document.page.title = document.tabTitle;
  }

  /// The text of the document changed or the caret moved.
  void _documentChanged(_Document document, PropertyChangedEvent event) {
    if (event.property == TextBuffer.textProperty && !document.isDirty) {
      _setDirty(document, true);
    }
    if (identical(document, _activeDocument)) {
      _updateStatus();
    }
    _updateCommands();
  }

  /// Marks the document as changed or as saved.
  void _setDirty(_Document document, bool value) {
    if (document.isDirty == value) return;
    document.isDirty = value;
    _updateTabTitle(document);
    if (identical(document, _activeDocument)) {
      _updateTitle();
    }
  }

  /// Puts the name of the document into the title of the window.
  ///
  /// The title of the window goes to the system, and the name of the document
  /// stands in the title bar that the program draws itself.
  void _updateTitle() {
    final document = _activeDocument;
    if (document == null) {
      _window.title = 'Notepad';
      _titleLabel.text = 'Notepad';
      return;
    }
    _window.title = '${document.tabTitle} — Notepad';
    _titleLabel.text = document.name;
  }

  /// Puts the state of the document into the strip of the state.
  void _updateStatus() {
    final document = _activeDocument;
    if (document == null) {
      _status.text = 'No document';
      _countLabel.text = '0 characters';
      _typeLabel.text = 'Plain text';
      _zoomLabel.text = '${(_zoom * 100).round()}%';
      _lineEndingLabel.text = 'LF';
      _encodingLabel.text = 'UTF-8';
      return;
    }
    final editor = document.editor;
    final text = editor.buffer.text;
    final offset = editor.caretOffset.clamp(0, text.length);
    // The place of the caret is counted without a list of the matches, so a
    // long document does not slow the strip of the state down.
    var line = 1;
    var breakAt = text.indexOf('\n');
    while (breakAt >= 0 && breakAt < offset) {
      line++;
      breakAt = text.indexOf('\n', breakAt + 1);
    }
    final breakBefore = offset > 0 ? text.lastIndexOf('\n', offset - 1) : -1;
    final column = offset - breakBefore;
    _status.text = 'Ln $line, Col $column';
    _countLabel.text = '${text.length} characters';
    _zoomLabel.text = '${(_zoom * 100).round()}%';
    _lineEndingLabel.text = document.lineEnding == '\r\n' ? 'CRLF' : 'LF';
    _encodingLabel.text = _encodingName(document.encoding);
  }

  /// Tells the commands of the text that the state of the document changed.
  void _updateCommands() {
    for (final command in [
      _undoCommand,
      _redoCommand,
      _cutCommand,
      _copyCommand,
      _deleteCommand,
      _saveCommand,
      _closeCommand,
    ]) {
      command.notifyChanged();
    }
    _updateFormatBar();
  }

  /// Shows the styles of the chosen text in the panel of the styles.
  ///
  /// The button of a style stands out when the style stands at the chosen
  /// text, so the program tells the user what the chosen text looks like.
  void _updateFormatBar() {
    final editor = _activeDocument?.editor;
    final hasDocument = editor != null;
    for (final button in <Button>[
      _boldButton,
      _italicButton,
      _underlineButton,
      _strikethroughButton,
    ]) {
      // Without a document there is no text to make bold, so the buttons of
      // the styles rest.
      button.isEnabled = hasDocument;
    }
    if (editor == null) return;
    _setFormatState(_boldButton, editor.isBold);
    _setFormatState(_italicButton, editor.isItalic);
    _setFormatState(_underlineButton, editor.isUnderlined);
    _setFormatState(_strikethroughButton, editor.isStrikethrough);
  }

  /// Shows the state of one style of the chosen text.
  ///
  /// A button of a toolbar is a ghost at rest: the plate and the line around
  /// it come only with the style that stands at the chosen text.
  void _setFormatState(Button button, bool isActive) {
    if (isActive) {
      button
        ..setLocalValue(Button.backgroundProperty, _activeFill)
        ..setLocalValue(Button.borderColorProperty, _activeBorder)
        ..setLocalValue(Button.borderBottomColorProperty, _activeBorder)
        ..setLocalValue(Button.borderWidthProperty, 1.0);
      return;
    }
    _rest(button);
  }

  /// Changes the zoom of the text.
  void _setZoom(double value) {
    final zoom = value.clamp(_minZoom, _maxZoom).toDouble();
    if (zoom == _zoom) return;
    _zoom = zoom;
    for (final document in _documents) {
      document.editor.fontSize = _baseFontSize * zoom;
    }
    _updateStatus();
  }

  /// Shows the strip of the state or takes it away.
  void _toggleStatus() {
    _status.isVisible = !_status.isVisible;
  }

  /// Takes the selected text away.
  void _deleteSelection() {
    final editor = _active.editor;
    if (editor.selection.isCollapsed) return;
    editor.buffer.insertText('');
  }

  /// Puts the time and the date into the text.
  void _insertTime() {
    final now = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    _active.editor.buffer.insertText(
      '${two(now.hour)}:${two(now.minute)} ${two(now.day)}/'
      '${two(now.month)}/${now.year}',
    );
  }

  /// Asks the user about the changes of the document.
  ///
  /// The question stands only when the document changed since the last save.
  /// The answer says whether the program saves the changes, throws them away or
  /// leaves the document as it is.
  Future<_Answer> _askAboutChanges(_Document document) async {
    final box = MessageBox(
      title: 'Notepad',
      message: 'Do you want to save the changes to ${document.name}?',
      buttons: const [DialogResult.yes, DialogResult.no, DialogResult.cancel],
    );
    final result = await box.show(window: _window);
    return switch (result) {
      DialogResult.yes => _Answer.save,
      DialogResult.no => _Answer.discard,
      _ => _Answer.cancel,
    };
  }

  /// The window asks the program before it closes.
  ///
  /// The window stays open while the program asks the user about the changes
  /// of the documents, and it closes when the program lets it.
  bool _closeRequested(Window window) {
    if (!_documents.any((document) => document.isDirty)) return true;
    _confirmAllChanges(close: true);
    return false;
  }

  /// Asks the user about the changes of every document and acts on the answer.
  Future<void> _confirmAllChanges({bool close = false}) async {
    for (final document in List<_Document>.from(_documents)) {
      if (!await _confirmChanges(document)) return;
    }
    if (close) _window.close();
  }

  /// Asks the user about the changes of the document and acts on the answer.
  ///
  /// The method returns whether the program may go on: the changes that were
  /// not saved stop the program when the user keeps them.
  Future<bool> _confirmChanges(_Document document) async {
    if (!document.isDirty) return true;
    final answer = await _askAboutChanges(document);
    if (answer == _Answer.cancel) return false;
    if (answer == _Answer.save) {
      final saved = await _saveDocumentOf(document);
      if (!saved) return false;
    }
    document.isDirty = false;
    _updateTabTitle(document);
    _updateTitle();
    return true;
  }

  /// Puts a new document into the editor.
  Future<void> _newDocument() async {
    _addDocument();
  }

  /// Opens a file of the system in a new tab of the editor.
  Future<void> _openDocument() async {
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

  /// Reads the file and puts its text into a new tab.
  Future<void> _openFile(String path) async {
    try {
      final bytes = await File(path).readAsBytes();
      final content = _decode(bytes);
      // A file that is open already comes to the front.
      final opened = _documents.indexWhere((document) => document.path == path);
      if (opened >= 0) {
        _showDocument(opened);
        return;
      }
      _addDocument(
        path: path,
        encoding: content.encoding,
        lineEnding: content.lineEnding,
        text: content.text,
      );
    } on FileSystemException catch (error) {
      await _showError('Cannot open the file.', error.message);
    }
  }

  /// Writes the document that the program works with into its file.
  Future<bool> _saveDocument() async {
    final document = _activeDocument;
    if (document == null) return false;
    return _saveDocumentOf(document);
  }

  /// Writes the document into the file of it.
  Future<bool> _saveDocumentOf(_Document document) async {
    final path = document.path;
    if (path == null) {
      final chosen = await _askForFile(document);
      if (chosen == null) return false;
      document.path = chosen;
      _updateTabTitle(document);
    }
    return _writeTo(document, document.path!);
  }

  /// Writes the document into the given file.
  ///
  /// The method writes the document into the file without asking for the name
  /// of it, so a program that knows the name of the file writes it at once.
  Future<bool> _writeTo(_Document document, String path) async {
    try {
      final text = document.editor.buffer.text.replaceAll(
        '\n',
        document.lineEnding,
      );
      await File(path).writeAsBytes(_encode(text, document.encoding));
    } on FileSystemException catch (error) {
      await _showError('Cannot save the file.', error.message);
      return false;
    }
    document.isDirty = false;
    _updateTabTitle(document);
    _updateTitle();
    return true;
  }

  /// Asks the system for the name of the file and writes the document into it.
  Future<void> _saveAs() async {
    final document = _activeDocument;
    if (document == null) return;
    final chosen = await _askForFile(document);
    if (chosen == null) return;
    document.path = chosen;
    _updateTabTitle(document);
    await _saveDocumentOf(document);
  }

  /// Asks the system for the name of the file of the document.
  Future<String?> _askForFile(_Document document) async {
    final dialog = FileDialog(_host)
      ..title = 'Save as'
      ..defaultName = document.name
      ..filters = const [
        FileDialogFilter(name: 'Text documents (*.txt)', extensions: ['txt']),
        FileDialogFilter(name: 'All files (*.*)', extensions: ['*']),
      ];
    return dialog.showSave(_window);
  }

  /// Closes the document that the program works with.
  ///
  /// The page of the document goes away, and the editor shows the next
  /// document. The last document leaves an empty editor behind, and the
  /// window stays open.
  Future<void> _closeDocument() async {
    final document = _activeDocument;
    if (document == null) return;
    await _view.closePage(document.page);
  }

  /// The program is asked before the page of a document is closed.
  ///
  /// The question stands only when the document changed since the last save.
  /// The document goes away when the user lets it go.
  Future<bool> _confirmClose(TabPage page) async {
    final document = _documentOf(page);
    if (document == null) return true;
    if (!await _confirmChanges(document)) return false;
    _documents.remove(document);
    _updateEmptyState();
    return true;
  }

  /// The text of the bytes of a file, the encoding of them and the ending of
  /// their lines.
  ///
  /// A file of Windows may be written in UTF-8 with a mark at the start or in
  /// UTF-16, and the editor keeps the encoding of the file, so a file that is
  /// saved again looks the same.
  ({String text, String encoding, String lineEnding}) _decode(List<int> bytes) {
    late final String text;
    late final String encoding;
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      text = utf8.decode(bytes.sublist(3), allowMalformed: true);
      encoding = 'utf-8-sig';
    } else if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
      text = _decodeUtf16(bytes, 2, littleEndian: true);
      encoding = 'utf-16le';
    } else if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
      text = _decodeUtf16(bytes, 2, littleEndian: false);
      encoding = 'utf-16be';
    } else {
      text = utf8.decode(bytes, allowMalformed: true);
      encoding = 'utf-8';
    }
    final lineEnding = text.contains('\r\n') ? '\r\n' : '\n';
    return (
      text: text.replaceAll('\r\n', '\n'),
      encoding: encoding,
      lineEnding: lineEnding,
    );
  }

  /// The bytes of the text in the encoding of the file.
  List<int> _encode(String text, String encoding) {
    switch (encoding) {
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

  /// The name of the encoding as the strip of the state shows it.
  String _encodingName(String encoding) => switch (encoding) {
    'utf-8-sig' => 'UTF-8 BOM',
    'utf-16le' => 'UTF-16 LE',
    'utf-16be' => 'UTF-16 BE',
    _ => 'UTF-8',
  };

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
  /// the state, the zoom of the text, the tabs of the documents and the scroll
  /// of the text.
  Future<void> runSmoke(SdlSkiaHost host) async {
    await host.showWindow(_window);
    _window.updateLayout();

    // The editor opens with one document.
    if (_documents.length != 1) {
      throw StateError('The editor did not open a document.');
    }

    // The last document goes away: the window stays open and the editor waits
    // for a new document.
    await _closeDocument();
    if (_documents.isNotEmpty) {
      throw StateError('The document did not go away.');
    }
    if (!_window.isOpen) {
      throw StateError('The window closed with the last document.');
    }
    if (!_emptyState.isVisible) {
      throw StateError('The editor did not show the empty state.');
    }
    if (_view.isVisible) {
      throw StateError(
        'The view of the documents stayed with the empty editor.',
      );
    }

    // A new document opens in the empty editor.
    _addDocument();
    if (_documents.length != 1) {
      throw StateError('The editor did not open a document.');
    }
    if (!_view.isVisible) {
      throw StateError('The view of the documents did not come back.');
    }

    // The text of the document changes, so the title carries the asterisk.
    final editor = _active.editor;
    editor.buffer.text = 'The text of the document.';
    _window.updateLayout();
    if (!_window.title.startsWith('*')) {
      throw StateError('The title of the window did not mark the change.');
    }
    if (!_status.text.startsWith('Ln 1, Col')) {
      throw StateError('The strip of the state did not show the place.');
    }

    // The change can be taken back.
    editor.document.undo();
    if (editor.buffer.text.isNotEmpty) {
      throw StateError('The change of the text was not taken back.');
    }
    editor.document.redo();
    if (editor.buffer.text != 'The text of the document.') {
      throw StateError('The change of the text was not returned.');
    }

    // A new document opens in its own tab, and the editor comes back to the
    // first one.
    _addDocument();
    if (_documents.length != 2) {
      throw StateError('The editor did not open a second document.');
    }
    if (identical(_active.editor, editor)) {
      throw StateError('The editor did not switch to the new document.');
    }
    if (documentNames.length != 2) {
      throw StateError('The strip of the tabs did not show the documents.');
    }
    if (!documentNames.any((name) => name.startsWith('*'))) {
      throw StateError('The strip of the tabs did not mark the change.');
    }
    _showDocument(0);
    if (!identical(_active.editor, editor)) {
      throw StateError('The editor did not switch back to the document.');
    }

    // The zoom changes the size of the font of the text.
    _setZoom(1.5);
    if (editor.fontSize != _baseFontSize * 1.5) {
      throw StateError('The zoom did not change the size of the font.');
    }
    _setZoom(1);

    // The styles of the chosen text change the look of the text, and the
    // program takes them back with the other changes.
    editor.buffer.moveCaret(0);
    editor.buffer.moveCaret(4, extendSelection: true);
    editor.toggleBold();
    if (!editor.isBold) {
      throw StateError('The chosen text did not become bold.');
    }
    if (editor.document.ranges.isEmpty) {
      throw StateError('The bold text did not leave a range in the document.');
    }
    editor.toggleItalic();
    if (!editor.isItalic) {
      throw StateError('The chosen text did not become slanted.');
    }
    editor.toggleBold();
    if (editor.isBold) {
      throw StateError('The chosen text did not lose its bold.');
    }
    if (!editor.isItalic) {
      throw StateError('The slant of the chosen text was taken away too.');
    }

    // The text of a long document scrolls in the window.
    editor.buffer.text = List.generate(
      400,
      (index) => 'Line $index of the document.',
    ).join('\n');
    editor.buffer.moveCaret(0);
    _window.updateLayout();
    if (!editor.isScrollBarVisible) {
      throw StateError('The text of the document does not scroll.');
    }
    final offset = editor.verticalOffset;
    _window.dispatchMouseWheel(
      Point(editor.bounds.left + 20, editor.bounds.top + 20),
      deltaY: -1,
    );
    if (editor.verticalOffset <= offset) {
      throw StateError('The wheel did not scroll the text.');
    }

    // The document is written into a file and read back.
    final file = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}dui_notepad.txt',
    );
    await _writeTo(_active, file.path);
    if (!file.existsSync()) {
      throw StateError('The document was not written into the file.');
    }
    if (_window.title.startsWith('*')) {
      throw StateError('The title of the window did not mark the save.');
    }
    editor.buffer.text = '';
    await _openFile(file.path);
    if (_documents.length != 3) {
      throw StateError('The file did not open in its own tab.');
    }
    if (!_active.editor.buffer.text.contains('Line 399 of the document.')) {
      throw StateError('The file did not give its text back.');
    }
    // Every tab keeps its own text, and the file comes back to the front.
    _showDocument(0);
    if (_active.editor.buffer.text.isNotEmpty) {
      throw StateError('The first document did not keep its own text.');
    }
    _showDocument(2);
    if (!_active.editor.buffer.text.contains('Line 399 of the document.')) {
      throw StateError('The file did not give its text back to its tab.');
    }

    // The window asks the user about the changes that are not saved, and it
    // stays open while the question stands. Every document that changed gets
    // its own question, so the smoke answers them one after another.
    _active.editor.buffer.text = 'A change that is not saved.';
    final changed = _documents.where((document) => document.isDirty).length;
    if (changed == 0) {
      throw StateError('The smoke did not leave a document changed.');
    }
    if (_window.close()) {
      throw StateError('The window closed with changes that are not saved.');
    }
    var questions = 0;
    while (_window.isOpen && questions <= changed) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
      _window.updateLayout();
      if (!_window.isOpen) break;
      final dialog = _window.dialogLayer.content;
      if (dialog is! MessageBox) {
        throw StateError('The window did not ask about the changes.');
      }
      final no = dialog.buttons.firstWhere(
        (button) =>
            button.content is Label && (button.content! as Label).text == 'No',
      );
      final point = Point(
        no.bounds.left + no.bounds.width / 2,
        no.bounds.top + no.bounds.height / 2,
      );
      _window.dispatchPointerDown(point);
      _window.dispatchPointerUp(point);
      questions++;
    }
    if (questions != changed) {
      throw StateError('The window asked about the changes $questions times.');
    }
    if (_window.isOpen) {
      throw StateError('The window did not close after the answer.');
    }
    if (host.isOpen(_window)) {
      throw StateError(
        'The window of the system did not close with the window of the program.',
      );
    }

    for (var frame = 0; frame < 3 && host.isOpen(_window); frame++) {
      host.pumpEvents();
      host.presentWindow(_window);
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    print(
      'Native Notepad smoke passed: the tabs, the styles, the scroll and the '
      'file work.',
    );
  }
}
