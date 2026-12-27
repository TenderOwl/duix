import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// A control and the colors that the Aqua themes paint it with.
final class _Case {
  const _Case(this.name, this.build, this.light, this.dark);

  final String name;
  final UIElement Function() build;
  final List<int> light;
  final List<int> dark;
}

final _cases = <_Case>[
  _Case(
    'the button',
    () => Button(content: Label(text: 'Button')),
    [0xFFE5E5E5, 0xFFB4B4B4],
    [0xFF3E3E42, 0xFF55555A],
  ),
  _Case('the label', () => Label(text: 'Label'), [0xFF000000], [0xFFFFFFFF]),
  _Case('the link', () => Hyperlink(text: 'Link'), [0xFF3B7DD8], [0xFF5D8FC9]),
  _Case(
    'the disabled link',
    () => Hyperlink(text: 'Link')..isEnabled = false,
    [0xFF8E8E93],
    [0xFF6E6E73],
  ),
  _Case(
    'the group box',
    () => GroupBox(
      header: 'Group',
      content: Label(text: 'One'),
    ),
    [0xFFC8C8CC, 0xFF000000],
    [0xFF3D3D3F, 0xFFFFFFFF],
  ),
  _Case(
    'the list',
    () {
      final list = ListView<String>(model: ListModel<String>(['One']));
      list.selectionModel.select(0);
      return list;
    },
    // The list does not hold the focus, so the choice stands back to a
    // neutral color.
    [0x14000000, 0xFF000000],
    [0x14FFFFFF, 0xFFFFFFFF],
  ),
  _Case(
    'the list box',
    () => ListBox<String>(model: ListModel<String>(['One'])),
    [0xFFFFFFFF, 0xFFC8C8CC],
    [0xFF2C2C2E, 0xFF55555A],
  ),
  _Case(
    'the combo box',
    () => ComboBox<String>(model: ListModel<String>(['One'])),
    [0xFFFFFFFF, 0xFF9A9A9A, 0xFF000000],
    [0xFF2C2C2E, 0xFF55555A, 0xFFFFFFFF],
  ),
  _Case(
    'the menu',
    () => Menu(items: [MenuItem(text: 'One')]),
    [0xFFFFFFFF, 0xFFB4B4B4, 0xFF000000],
    [0xFF2C2C2E, 0xFF55555A, 0xFFFFFFFF],
  ),
  _Case(
    'the tree',
    () => TreeView<String>(nodes: [TreeNode<String>('One')]),
    [0xFF000000],
    [0xFFFFFFFF],
  ),
  _Case(
    'the check box',
    () => CheckBox(text: 'Check', isChecked: true),
    [0xFFFFFFFF, 0xFF8A8A8A, 0xFF3B7DD8, 0xFF000000],
    [0xFF2C2C2E, 0xFF6E6E73, 0xFF8E8E93, 0xFFFFFFFF],
  ),
  _Case(
    'the radio button',
    () => RadioButton<String>(value: 'a', text: 'Radio', isChecked: true),
    [0xFFFFFFFF, 0xFF8A8A8A, 0xFF3B7DD8, 0xFF000000],
    [0xFF2C2C2E, 0xFF6E6E73, 0xFF8E8E93, 0xFFFFFFFF],
  ),
  _Case(
    'the switch that is off',
    () => Switch(text: 'Switch'),
    [0xFFCCCCCC, 0xFF9A9A9A, 0xFFFFFFFF, 0xFF000000],
    [0xFF4A4A4C, 0xFF6E6E73, 0xFFE5E5EA, 0xFFFFFFFF],
  ),
  _Case(
    'the switch that is on',
    () => Switch(text: 'Switch', isChecked: true),
    [0xFF3B7DD8, 0xFFFFFFFF, 0xFF000000],
    [0xFF8E8E93, 0xFFE5E5EA, 0xFFFFFFFF],
  ),
  _Case(
    'the slider',
    () => Slider(value: 40),
    [0xFFC4C4C4, 0xFF3B7DD8, 0xFFFFFFFF],
    [0xFF3A3A3C, 0xFF8E8E93, 0xFFE5E5EA],
  ),
  _Case(
    'the progress bar',
    () => ProgressBar(value: 0.5),
    [0xFFDCDCDC, 0xFF3B7DD8],
    [0xFF2C2C2E, 0xFF8E8E93],
  ),
  _Case(
    'the scroll bar',
    () => ScrollBar(minimum: 0, maximum: 100, value: 30),
    [0xFFEFEFEF, 0xFF3B7DD8, 0xFF4A4A4A],
    [0xFF2C2C2E, 0xFF8E8E93, 0xFFB0B0B5],
  ),
  _Case('the separator', () => Separator(), [0xFFC8C8CC], [0xFF3D3D3F]),
  _Case(
    'the frame',
    () => Border(content: Label(text: 'Frame')),
    [0xFFF5F5F5],
    [0xFF2A2A2C],
  ),
  _Case(
    'the field',
    () => TextBox(text: 'Field'),
    [0xFFFFFFFF, 0xFF000000],
    [0xFF2C2C2E, 0xFFFFFFFF],
  ),
];

void main() {
  for (final testCase in _cases) {
    test('the light theme paints ${testCase.name}', () async {
      final drawn = await _colorsOf(testCase.build(), aquaLightTheme);

      expect(drawn, containsAll(testCase.light));
    });

    test('the dark theme paints ${testCase.name}', () async {
      final drawn = await _colorsOf(testCase.build(), aquaDarkTheme);

      expect(drawn, containsAll(testCase.dark));
    });
  }

  test('the light theme gives the large shapes soft corners', () {
    final window = Window(content: Label(text: 'Themed'))
      ..theme = aquaLightTheme;
    final card = Surface(content: Label(text: 'Card'))..theme = aquaLightTheme;
    final dialog = MessageBox(title: 'Save?')..theme = aquaLightTheme;
    final menu = Menu(items: [MenuItem(text: 'Open')])..theme = aquaLightTheme;

    expect(window.cornerRadius, Radii.r12);
    expect(window.cornerSmoothing, CornerSmoothing.squircle);
    expect(card.cornerSmoothing, CornerSmoothing.squircle);
    expect(dialog.cornerSmoothing, CornerSmoothing.squircle);
    expect(menu.cornerSmoothing, CornerSmoothing.squircle);
  });

  test('the light theme paints the background of the window', () async {
    final window = Window(content: Label(text: 'Themed'))
      ..theme = aquaLightTheme;

    expect(window.resolvedBackground.value, 0xFFECECEC);
    expect(
      window.getValueSource(Window.backgroundProperty),
      DuiValueSource.implicit,
    );
  });

  test('the dark theme paints the background of the window', () async {
    final window = Window(content: Label(text: 'Themed'))
      ..theme = aquaDarkTheme;

    expect(window.resolvedBackground.value, 0xFF1E1E1E);
  });

  test('both themes paint the same set of properties', () {
    expect(_shapeOf(aquaDarkTheme), _shapeOf(aquaLightTheme));
  });

  test('the theme paints the halo of the focus', () async {
    final button = Button(content: Label(text: 'Button'));
    final window = Window(width: 200, height: 120, content: button)
      ..theme = aquaLightTheme;
    button.focus();
    await window.show();

    final renderer = RecordingDrawingContext();
    window.renderFrame(renderer);

    expect(_glowColors(renderer), contains(0xFF3B7DD8));
  });

  test('the dark theme paints the halo of the focus', () async {
    final button = Button(content: Label(text: 'Button'));
    final window = Window(width: 200, height: 120, content: button)
      ..theme = aquaDarkTheme;
    button.focus();
    await window.show();

    final renderer = RecordingDrawingContext();
    window.renderFrame(renderer);

    expect(_glowColors(renderer), contains(0xFF9E9EA4));
  });

  test('the button of the theme takes the gradient of the theme', () async {
    final button = Button(content: Label(text: 'Button'));
    final window = Window(width: 200, height: 120, content: button)
      ..theme = aquaLightTheme;
    await window.show();

    expect(button.resolvedLook.hasGradient, isTrue);
  });

  test('the default button paints the color of the theme', () async {
    final button = Button(content: Label(text: 'Button'), isDefault: true);
    final window = Window(width: 200, height: 120, content: button)
      ..theme = aquaLightTheme;
    await window.show();

    expect(button.resolvedLook.gradientBottom, button.resolvedBackground);
    expect(button.resolvedLook.gradientTop, isNot(const Color(0xFFFFFFFF)));
  });

  test('the accent token holds the accent of the theme', () {
    expect(
      aquaLightTheme.token<Color>(aquaAccentToken),
      const Color(0xFF3B7DD8),
    );
    expect(
      aquaDarkTheme.token<Color>(aquaAccentToken),
      const Color(0xFF8E8E93),
    );
  });

  test('the aqua theme of the mode', () {
    expect(aquaTheme(isDark: false), same(aquaLightTheme));
    expect(aquaTheme(isDark: true), same(aquaDarkTheme));
  });
}

Future<List<int>> _colorsOf(UIElement control, Theme theme) async {
  final window = Window(width: 240, height: 160, content: control)
    ..theme = theme;
  await window.show();
  final renderer = RecordingDrawingContext();
  window.renderFrame(renderer);

  return renderer.commands.map(_colorOf).whereType<int>().toList();
}

int? _colorOf(DrawCommand command) {
  if (command is DrawRectCommand) return command.paint.color.value;
  if (command is DrawRoundedRectCommand) return command.paint.color.value;
  if (command is DrawSquircleRectCommand) return command.paint.color.value;
  if (command is DrawLineCommand) return command.paint.color.value;
  if (command is DrawPathCommand) return command.paint.color.value;
  if (command is DrawImageCommand) return command.paint.color.value;
  if (command is DrawTextCommand) return command.color.value;
  return null;
}

/// The colors of the halos around the shapes.
List<int> _glowColors(RecordingDrawingContext renderer) => renderer.commands
    .whereType<DrawRoundedRectCommand>()
    .map((command) => command.paint.glow?.color.value)
    .whereType<int>()
    .toList();

/// The styles of a theme with the properties of every style.
List<String> _shapeOf(Theme theme) => theme.allStyles
    .map(
      (style) =>
          '${style.targetType}:'
          '${style.setters.map((setter) => setter.property.name).toList()}',
    )
    .toList();
