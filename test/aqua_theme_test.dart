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
    [0xFFE5E5E5],
    [0xFF3E3E42],
  ),
  _Case(
    'the label',
    () => Label(text: 'Label'),
    [0xFF000000],
    [0xFFFFFFFF],
  ),
  _Case(
    'the link',
    () => Hyperlink(text: 'Link'),
    [0xFF007AFF],
    [0xFF0A84FF],
  ),
  _Case(
    'the disabled link',
    () => Hyperlink(text: 'Link')..isEnabled = false,
    [0xFF8E8E93],
    [0xFF8E8E93],
  ),
  _Case(
    'the group box',
    () => GroupBox(header: 'Group', content: Label(text: 'One')),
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
    [0x33007AFF],
    [0x330A84FF],
  ),
  _Case(
    'the list box',
    () => ListBox<String>(model: ListModel<String>(['One'])),
    [0xFFFFFFFF, 0xFFC8C8CC],
    [0xFF1C1C1E, 0xFF3E3E42],
  ),
  _Case(
    'the combo box',
    () => ComboBox<String>(model: ListModel<String>(['One'])),
    [0xFFFFFFFF, 0xFFC8C8CC],
    [0xFF1C1C1E, 0xFF3E3E42],
  ),
  _Case(
    'the menu',
    () => Menu(items: [MenuItem(text: 'One')]),
    [0xFFFFFFFF, 0xFFC8C8CC, 0xFF000000],
    [0xFF1C1C1E, 0xFF3E3E42, 0xFFFFFFFF],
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
    [0xFFFFFFFF, 0xFFB0B0B5, 0xFF007AFF, 0xFF000000],
    [0xFF1C1C1E, 0xFF5E5E63, 0xFF0A84FF, 0xFFFFFFFF],
  ),
  _Case(
    'the radio button',
    () => RadioButton<String>(value: 'a', text: 'Radio', isChecked: true),
    [0xFFB0B0B5, 0xFF007AFF, 0xFF000000],
    [0xFF5E5E63, 0xFF0A84FF, 0xFFFFFFFF],
  ),
  _Case(
    'the switch that is off',
    () => Switch(text: 'Switch'),
    [0xFFE6E6E6, 0xFFC7C7CC, 0xFFFFFFFF],
    [0xFF39393D, 0xFF48484C, 0xFFE5E5EA],
  ),
  _Case(
    'the switch that is on',
    () => Switch(text: 'Switch', isChecked: true),
    [0xFF007AFF],
    [0xFF0A84FF],
  ),
  _Case(
    'the slider',
    () => Slider(value: 40),
    [0xFFD8D8DC, 0xFF007AFF, 0xFFFFFFFF],
    [0xFF3A3A3C, 0xFF0A84FF, 0xFFE5E5EA],
  ),
  _Case(
    'the progress bar',
    () => ProgressBar(value: 0.5),
    [0xFFDCDCDC, 0xFF007AFF],
    [0xFF3A3A3C, 0xFF0A84FF],
  ),
  _Case(
    'the scroll bar',
    () => ScrollBar(minimum: 0, maximum: 100, value: 30),
    [0xFFEFEFEF, 0xFFB4B4B8],
    [0xFF2C2C2E, 0xFF636366],
  ),
  _Case(
    'the separator',
    () => Separator(),
    [0xFFC8C8CC],
    [0xFF3D3D3F],
  ),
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
    [0xFF1C1C1E, 0xFFFFFFFF],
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

  test('the theme paints the ring of the focus', () async {
    final button = Button(content: Label(text: 'Button'));
    final window = Window(width: 200, height: 120, content: button)
      ..theme = aquaLightTheme;
    button.focus();
    await window.show();

    final renderer = RecordingDrawingContext();
    window.renderFrame(renderer);

    expect(_rectColors(renderer), contains(0xFF007AFF));
  });

  test('the accent token holds the accent of the theme', () {
    expect(
      aquaLightTheme.token<Color>(aquaAccentToken),
      const Color(0xFF007AFF),
    );
    expect(
      aquaDarkTheme.token<Color>(aquaAccentToken),
      const Color(0xFF0A84FF),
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
  if (command is DrawLineCommand) return command.paint.color.value;
  if (command is DrawPathCommand) return command.paint.color.value;
  if (command is DrawPathCommand) return command.paint.color.value;
  if (command is DrawImageCommand) return command.paint.color.value;
  if (command is DrawTextCommand) return command.color.value;
  return null;
}

List<int> _rectColors(RecordingDrawingContext renderer) => renderer.commands
    .where((command) =>
        command is DrawRectCommand || command is DrawRoundedRectCommand)
    .map((command) =>
        command is DrawRectCommand
            ? command.paint.color.value
            : (command as DrawRoundedRectCommand).paint.color.value)
    .toList();

/// The styles of a theme with the properties of every style.
List<String> _shapeOf(Theme theme) => theme.allStyles
    .map((style) => '${style.targetType}:'
        '${style.setters.map((setter) => setter.property.name).toList()}')
    .toList();
