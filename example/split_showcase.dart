import 'dart:async';

import 'package:duix/dui.dart';
import 'package:duix/icons.dart';
import 'package:duix/native.dart';

/// A window that shows the parts of the toolkit in one screen.
///
/// The window is the inspector of the Tactile style: it holds a sidebar with
/// a tree of the sections of the style and a content with the settings of the
/// theme. The two headers of the window are two bars of their own, and the
/// vertical line of the split view tells them from each other.
///
/// The window shows the theme of the set in the dark mode, because the dark
/// theme is the hard one: the layers of gray stand a step away from each
/// other, and a shadow is not seen on a dark canvas.
Future<void> main(List<String> args) async {
  final host = await SdlSkiaHost.initialize(
    diagnosticsEnabled: args.contains('--diagnostics'),
  );
  final showcase = _Showcase();
  final application = Application(host: host);
  showcase.bindHotkeys(application.hotkeys);
  try {
    if (args.contains('--smoke')) {
      await showcase.runSmoke(host);
    } else {
      await application.run(showcase.window);
    }
  } finally {
    host.dispose();
  }
}

/// The height of the two headers of the window.
///
/// The two bars are of the same height, so the line that tells the sidebar
/// from the content stands straight from the top of the window to the bottom
/// of it.
const double _headerHeight = 40;

/// The width of the sidebar of the window.
const double _sidebarWidth = 230;

/// The width of the controls that stand at the right of a row of a card.
///
/// The controls of one card are of the same width, so their left edges stand
/// in one line and the card reads as a table of the settings.
const double _controlWidth = 240;

/// The hue of the accent that the window starts with.
const double _defaultHue = 255;

/// A place of the tree of the sidebar.
final class _Place {
  const _Place(this.title, {this.icon, this.isGroup = false});

  /// The name of the place.
  final String title;

  /// The icon of the place.
  final String? icon;

  /// Whether the place names a group of places.
  final bool isGroup;
}

/// The window of the inspector.
final class _Showcase {
  _Showcase() {
    _buildSidebar();
    _buildContent();
    _buildPalette();

    _split = NavigationSplitView(
      sidebar: _sidebarColumn,
      content: _contentColumn,
      sidebarWidth: _sidebarWidth,
      minSidebarWidth: 180,
      maxSidebarWidth: 320,
    );
    _overlay = Overlay(child: _split);
    _overlay.addOverlay(
      _palette,
      horizontal: HorizontalAlignment.stretch,
      vertical: VerticalAlignment.stretch,
    );

    _window =
        Window(
            title: 'Tactile Inspector',
            width: 1180,
            height: 760,
            content: _overlay,
          )
          // The window draws its own title bar, so the frame of the system comes
          // off, and the border of the window resizes it while the frame is gone.
          ..hasSystemFrame = false
          ..resizeBorder = 6;
    _window.iconTheme.addAll(phosphorIcons);
    _window.theme = tactileDarkTheme;
    _applyTheme();
  }

  late final Window _window;
  late final NavigationSplitView _split;
  late final Overlay _overlay;
  late final CommandPalette _palette;

  late final StackPanel _sidebarColumn;
  late final HeaderBar _sidebarHeader;
  late final SearchField _searchField;
  late final Overlay _searchBox;
  late final Button _toggleButton;
  late final Label _themeLabel;
  late final Button _themeButton;

  late final StackPanel _contentColumn;
  late final HeaderBar _contentHeader;
  late final Label _titleLabel;
  late final Button _resetButton;
  late final Button _saveButton;
  late final Surface _appearanceCard;
  late final Surface _surfaceCard;
  late final Slider _hueSlider;
  late final Switch _darkSwitch;
  late final Switch _compactSwitch;
  late final TextBox _titleField;
  late final ComboBox<String> _cornerStyle;

  /// The hue of the accent of the theme.
  double _hue = _defaultHue;

  /// Whether the window shows the dark theme.
  bool _isDark = true;

  /// The window of the inspector.
  Window get window => _window;

  /// Binds the hotkeys of the commands of the window.
  void bindHotkeys(HotkeyRegistry hotkeys) {
    hotkeys.bind(
      Hotkey.parse('Ctrl+K'),
      CallbackCommand(name: 'command-palette', onExecute: _openPalette),
    );
    hotkeys.bind(
      Hotkey.parse('Ctrl+B'),
      CallbackCommand(name: 'toggle-sidebar', onExecute: _toggleSidebar),
    );
  }

  /// Builds the sidebar of the window.
  void _buildSidebar() {
    // The button of the sidebar is a sign, not a plate: it keeps neither the
    // fill nor the frame of the theme, and it takes a soft fill under the
    // pointer.
    _toggleButton = Button(
      icon: 'list',
      iconSize: 15,
      variant: ButtonVariant.minimal,
      onClick: _toggleSidebar,
    );
    _searchField = SearchField(fontSize: 13)
      ..minWidth = 120
      ..expandsHorizontally = true;
    // The field of the search is empty at the start, so the sign of the
    // search and the name of it stand over it until the user types.
    final hint = StackPanel(
      orientation: Orientation.horizontal,
      spacing: 6,
      children: [
        Icon(iconName: 'magnifying-glass', size: 13),
        Label(text: 'Search', fontSize: 13, color: const Color(0xFF8A9099)),
      ],
    )..margin = const EdgeInsets.only(left: 10);
    final search = Overlay();
    search.addOverlay(hint, vertical: VerticalAlignment.center);
    _searchField.addPropertyListener((event) {
      if (!identical(event.property, TextBox.textProperty)) return;
      hint.isVisible = _searchField.text.isEmpty;
    });
    _searchBox = search..child = _searchField;

    // The bar over the sidebar draws no buttons of the window: the buttons of
    // the window stand in the bar over the content.
    _sidebarHeader = HeaderBar(
      start: [_toggleButton, _searchBox],
      controlsPlacement: WindowControlsPlacement.none,
    )..height = _headerHeight;

    final tree =
        TreeView<_Place>(
            nodes: [
              TreeNode<_Place>(
                const _Place('Workspace', isGroup: true),
                children: [
                  TreeNode<_Place>(
                    const _Place('Design Tokens'),
                    children: [
                      TreeNode<_Place>(
                        const _Place('Colors & OKLCH', icon: 'swatches'),
                      ),
                      TreeNode<_Place>(
                        const _Place('Typography', icon: 'text-aa'),
                      ),
                      TreeNode<_Place>(
                        const _Place('Elevation', icon: 'stack'),
                      ),
                      TreeNode<_Place>(
                        const _Place('Corners', icon: 'corners-out'),
                      ),
                    ],
                  ),
                  TreeNode<_Place>(
                    const _Place('Components'),
                    children: [
                      TreeNode<_Place>(const _Place('Buttons', icon: 'cursor')),
                      TreeNode<_Place>(const _Place('Fields', icon: 'textbox')),
                      TreeNode<_Place>(const _Place('Lists', icon: 'list')),
                    ],
                  ),
                ],
              ),
              TreeNode<_Place>(
                const _Place('Favorites', isGroup: true),
                children: [
                  TreeNode<_Place>(const _Place('Quick Actions', icon: 'star')),
                  TreeNode<_Place>(const _Place('Shortcuts', icon: 'gear')),
                ],
              ),
            ],
            nodeTemplate: _placeRow,
          )
          ..expandsVertically = true
          ..padding = const EdgeInsets.symmetric(vertical: 8, horizontal: 8);
    // The tree of the sidebar stands open, so the places under it are seen
    // right away.
    tree.expandAll();

    _themeLabel = Label(text: 'tactile-dark', fontSize: 12);
    // The button of the theme is a sign as well: it keeps neither the fill
    // nor the frame of the theme, so it does not weigh down the corner of the
    // sidebar.
    _themeButton = Button(
      icon: 'sun',
      iconSize: 14,
      variant: ButtonVariant.minimal,
      onClick: _toggleTheme,
    );

    _sidebarColumn = StackPanel(
      children: [
        _sidebarHeader,
        // The tree takes the room that is left over, and the foot of the
        // sidebar stands at the bottom of it.
        tree,
        // The line above the foot of the sidebar and the line above the foot
        // of the content stand at the same height, so they read as one line
        // under the whole window.
        Separator(),
        StackPanel(
          orientation: Orientation.horizontal,
          spacing: 8,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          children: [_themeLabel..expandsHorizontally = true, _themeButton],
        ),
      ],
    );
  }

  /// The row of a place of the tree.
  ///
  /// A group of places stands back from the places under it, so the name of
  /// the group is small and quiet.
  UIElement _placeRow(TreeNode<_Place> node) {
    final place = node.value;
    if (place.isGroup) {
      return Label(
        text: place.title.toUpperCase(),
        fontSize: 11,
        color: const Color(0xFF8A9099),
      );
    }
    final icon = place.icon;
    if (icon == null) return Label(text: place.title, fontSize: 13);
    return StackPanel(
      orientation: Orientation.horizontal,
      spacing: 8,
      children: [
        Icon(iconName: icon, size: 14),
        Label(text: place.title, fontSize: 13),
      ],
    );
  }

  /// Builds the content of the window.
  void _buildContent() {
    _titleLabel = Label(text: 'Appearance & Tactile Tokens', fontSize: 14);
    _resetButton = Button(
      content: Label(text: 'Reset'),
      onClick: _reset,
    );
    _saveButton = Button(
      content: Label(text: 'Save'),
      onClick: _save,
    );
    _contentHeader = HeaderBar(
      start: [_titleLabel],
      end: [_resetButton, _saveButton],
    )..height = _headerHeight;

    _hueSlider = Slider(
      minimum: 0,
      maximum: 360,
      value: _defaultHue,
      step: 1,
      onChanged: _setHue,
    )..expandsHorizontally = true;
    _darkSwitch = Switch(isChecked: true, onChanged: _setDark);
    _compactSwitch = Switch(isChecked: false, onChanged: _setCompact);
    _titleField = TextBox(text: 'Tactile Inspector', fontSize: 13)
      ..minWidth = _controlWidth
      ..maxWidth = _controlWidth;
    _cornerStyle =
        ComboBox<String>(
            model: ListModel<String>(const [
              'Squircle (0.6)',
              'Rounded (0.2)',
              'Sharp (0.0)',
            ]),
            itemTemplate: (item) => Label(text: item, fontSize: 13),
            placeholder: 'Corner style',
          )
          ..minWidth = _controlWidth
          ..maxWidth = _controlWidth;
    // The style of the corners stands chosen from the start.
    _cornerStyle.selectionModel.select(0);

    _appearanceCard = Surface(
      content: StackPanel(
        children: [
          _row('Accent Hue', _hueSlider),
          _divider(),
          _row('Dark Mode', _darkSwitch),
          _divider(),
          _row('Compact Density', _compactSwitch),
        ],
      ),
    );

    _surfaceCard = Surface(
      content: StackPanel(
        children: [
          _row('Window Title', _titleField),
          _divider(),
          _row('Corner Style', _cornerStyle),
        ],
      ),
    );

    _contentColumn = StackPanel(
      children: [
        _contentHeader,
        // The cards take the room that is left over, and the buttons of the
        // foot of the content stand at the bottom of it.
        StackPanel(
          spacing: 24,
          padding: const EdgeInsets.all(24),
          children: [
            _group('Appearance', _appearanceCard),
            _group('Window & Surface', _surfaceCard),
          ],
        )..expandsVertically = true,
        // The line above the foot of the content stands at the same height as
        // the line above the foot of the sidebar.
        Separator(),
        StackPanel(
          orientation: Orientation.horizontal,
          spacing: 12,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          children: [
            Button(
              content: Label(text: 'Cancel'),
              onClick: _cancel,
            ),
            Label(text: '')..expandsHorizontally = true,
            Button(
              content: Label(text: 'Apply Now'),
              isDefault: true,
              onClick: _apply,
            ),
          ],
        ),
      ],
    );
  }

  /// A group of settings under a caption.
  UIElement _group(String caption, UIElement card) => StackPanel(
    spacing: 8,
    children: [
      Label(
        text: caption.toUpperCase(),
        fontSize: 11,
        color: const Color(0xFF8A9099),
      ),
      card,
    ],
  );

  /// A row of a card: the name of the setting and the control of it.
  ///
  /// The row keeps some room above and below the name of the setting, so the
  /// rows of a card do not touch each other.
  UIElement _row(String name, UIElement control) => StackPanel(
    orientation: Orientation.horizontal,
    spacing: 16,
    padding: const EdgeInsets.symmetric(vertical: 6),
    children: [
      Label(text: name, fontSize: 13)..expandsHorizontally = true,
      control,
    ],
  );

  /// The line between two rows of a card.
  ///
  /// The line inside a card is quiet: the white of the theme at six percent
  /// tells the rows of the card from each other without shouting.
  UIElement _divider() => Separator(color: const Color(0x0FFFFFFF));

  /// Builds the palette of the commands of the window.
  void _buildPalette() {
    _palette = CommandPalette(
      items: [
        CommandPaletteItem(
          title: 'Colors & OKLCH',
          category: 'Design Tokens',
          command: CallbackCommand(name: 'go-colors', onExecute: _noop),
        ),
        CommandPaletteItem(
          title: 'Typography',
          category: 'Design Tokens',
          command: CallbackCommand(name: 'go-typography', onExecute: _noop),
        ),
        CommandPaletteItem(
          title: 'Elevation',
          category: 'Design Tokens',
          command: CallbackCommand(name: 'go-elevation', onExecute: _noop),
        ),
        CommandPaletteItem(
          title: 'Switch the theme',
          category: 'View',
          hotkey: Hotkey.parse('Ctrl+Shift+D'),
          command: CallbackCommand(
            name: 'switch-theme',
            onExecute: _toggleTheme,
          ),
        ),
        CommandPaletteItem(
          title: 'Reset the settings',
          category: 'Settings',
          command: CallbackCommand(name: 'reset', onExecute: _reset),
        ),
        CommandPaletteItem(
          title: 'Save the settings',
          category: 'Settings',
          hotkey: Hotkey.parse('Ctrl+S'),
          command: CallbackCommand(name: 'save', onExecute: _save),
        ),
      ],
    );
  }

  /// Opens the palette of the commands.
  void _openPalette() {
    _palette.open();
    _window.requestFrame();
  }

  /// The slider of the hue of the accent repaints the theme.
  ///
  /// The theme is a plain value, so the window takes a new one and the tree
  /// of the controls stands the same: the controls are painted again, but
  /// they are not built again.
  void _setHue(double value) {
    _hue = value;
    _window.theme = tactileThemeWithHue(isDark: _isDark, hue: value);
    _applyTheme();
    _window.requestFrame();
  }

  /// The switch of the dark mode takes the theme of the mode.
  void _setDark(bool value) {
    _isDark = value;
    _window.theme = tactileThemeWithHue(isDark: _isDark, hue: _hue);
    _applyTheme();
    _window.requestFrame();
  }

  /// The switch of the density takes the room of the rows of the cards.
  void _setCompact(bool value) {
    final padding = value ? 8.0 : 16.0;
    _appearanceCard.padding = EdgeInsets.symmetric(
      horizontal: padding,
      vertical: padding,
    );
    _surfaceCard.padding = EdgeInsets.symmetric(
      horizontal: padding,
      vertical: padding,
    );
    _window.requestFrame();
  }

  /// The button of the theme takes the theme of the other mode.
  void _toggleTheme() {
    _setDark(!_isDark);
    _themeLabel.text = _isDark ? 'tactile-dark' : 'tactile-light';
    _themeButton.icon = _isDark ? 'sun' : 'moon';
  }

  /// The button of the sidebar takes the sidebar away and comes back.
  ///
  /// The button stands over the sidebar while the sidebar stands beside the
  /// content, and it stands at the start of the bar over the content while
  /// the sidebar is away. The sidebar itself slides out of the way, so the
  /// button that comes back has a place to stand in.
  void _toggleSidebar() {
    if (_split.collapsed) {
      _split.collapsed = false;
      _sidebarHeader.start = [_toggleButton, _searchBox];
      _contentHeader.start = [_titleLabel];
    } else {
      _split.collapsed = true;
      _sidebarHeader.start = [_searchBox];
      _contentHeader.start = [_toggleButton, _titleLabel];
    }
    _window.requestFrame();
  }

  /// The button of the header puts the settings back as they were.
  void _reset() {
    _hueSlider.value = _defaultHue;
    _hue = _defaultHue;
    _darkSwitch.isChecked = true;
    _isDark = true;
    _compactSwitch.isChecked = false;
    _setCompact(false);
    _titleField.text = 'Tactile Inspector';
    _window.title = 'Tactile Inspector';
    _window.theme = tactileThemeWithHue(isDark: _isDark, hue: _hue);
    _applyTheme();
    _window.requestFrame();
  }

  /// The button of the header keeps the settings of the program.
  void _save() {
    _window.title = _titleField.text;
    _window.requestFrame();
  }

  /// The button of the foot takes the changes back.
  void _cancel() {
    _reset();
  }

  /// The button of the foot takes the changes in.
  void _apply() {
    _save();
  }

  /// Takes the colors of the theme for the parts of the window that need
  /// them.
  ///
  /// The bar over the sidebar stands on the fill of the sidebar, and the
  /// theme names that fill. The theme changes with the hue of the accent, so
  /// the bar takes the new color every time the theme changes.
  void _applyTheme() {
    final theme = _window.theme;
    final sidebar = theme?.token(tactileSidebarToken);
    if (sidebar != null) {
      _sidebarHeader.setLocalValue(HeaderBar.backgroundProperty, sidebar);
    }
    final canvas = theme?.token(tactileCanvasBaseToken);
    if (canvas != null) {
      _contentHeader.setLocalValue(HeaderBar.backgroundProperty, canvas);
    }
  }

  /// Does nothing at all.
  void _noop() {}

  /// Checks the window of the inspector.
  Future<void> runSmoke(SdlSkiaHost host) async {
    await host.showWindow(_window);
    _window.updateLayout();

    // The two bars of the window are of the same height, and the sidebar
    // stands beside the content.
    if (_sidebarHeader.height != _contentHeader.height) {
      throw StateError(
        'The two bars of the window are not of the same height.',
      );
    }
    if (_split.sidebarWidth != _sidebarWidth) {
      throw StateError('The sidebar did not take its place in the window.');
    }

    // The slider of the hue repaints the theme and the tree of the controls
    // stands the same.
    final before = _window.theme;
    _setHue(120);
    if (identical(_window.theme, before)) {
      throw StateError('The theme did not change with the hue.');
    }
    if (_window.theme!.token(tactileAccentToken) ==
        tactileDarkTheme.token(tactileAccentToken)) {
      throw StateError('The accent of the theme did not change with the hue.');
    }

    // The palette of the commands opens over the content.
    _openPalette();
    _window.updateLayout();
    if (!_palette.isOpen) {
      throw StateError('The palette of the commands did not open.');
    }

    for (var frame = 0; frame < 3 && host.isOpen(_window); frame++) {
      host.pumpEvents();
      host.presentWindow(_window);
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    print('Split showcase smoke passed: 3 frames rendered.');
  }
}
