import 'package:duix/dui.dart';
import 'package:duix/icons.dart';
import 'package:test/test.dart';

/// The color of the fill of the shapes of the picture of an icon.
///
/// The icon takes the color of the theme, and the color reaches the shapes of
/// the picture, so the fill of the shapes is the color of the icon.
Color _fillOf(Icon icon) {
  final picture = icon.picture;
  expect(picture, isA<SvgPicture>());
  final shapes = (picture! as SvgPicture).shapes;
  expect(shapes, isNotEmpty);
  return shapes.first.fill!.color;
}

void main() {
  test('the light theme of Blueprint paints the icon of the program', () {
    final icon = Icon(iconName: 'plus');
    final window = Window(width: 200, height: 100, content: icon)
      ..theme = blueprintLightTheme;
    window.iconTheme.addAll(phosphorIcons);

    expect(icon.resolvedColor.value, 0xFF1C2127);
  });

  test('the dark theme of Blueprint paints the icon of the program', () {
    final icon = Icon(iconName: 'plus');
    final window = Window(width: 200, height: 100, content: icon)
      ..theme = blueprintDarkTheme;
    window.iconTheme.addAll(phosphorIcons);

    expect(icon.resolvedColor.value, 0xFFF6F7F9);
  });

  test('the dark theme of Aqua paints the icon of the program', () {
    final icon = Icon(iconName: 'plus');
    final window = Window(width: 200, height: 100, content: icon)
      ..theme = aquaDarkTheme;
    window.iconTheme.addAll(phosphorIcons);

    expect(icon.resolvedColor.value, 0xFFFFFFFF);
  });

  test('the icon of the button takes the color of the theme', () {
    final button = Button(icon: 'plus');
    final window = Window(width: 200, height: 100, content: button)
      ..theme = blueprintDarkTheme;
    window.iconTheme.addAll(phosphorIcons);

    final icon = button.content! as Icon;
    expect(icon.resolvedColor.value, 0xFFF6F7F9);
  });

  test('the icon of the button of the primary intent is white', () {
    final button = Button(icon: 'plus')..addCssClass('intent-primary');
    final window = Window(width: 200, height: 100, content: button)
      ..theme = blueprintDarkTheme;
    window.iconTheme.addAll(phosphorIcons);

    final icon = button.content! as Icon;
    expect(icon.resolvedColor.value, 0xFFFFFFFF);
  });

  test('the icon of the outline button of the primary intent is blue', () {
    final button = Button(icon: 'plus', variant: ButtonVariant.outline)
      ..addCssClass('intent-primary');
    final window = Window(width: 200, height: 100, content: button)
      ..theme = blueprintDarkTheme;
    window.iconTheme.addAll(phosphorIcons);

    final icon = button.content! as Icon;
    expect(icon.resolvedColor.value, 0xFF8ABBFF);
  });

  test('the icon in the box of the button takes the color of the intent', () {
    final icon = Icon(iconName: 'plus');
    final button = Button(
      content: Box(
        orientation: Orientation.horizontal,
        spacing: 8,
        children: [
          icon,
          Label(text: 'Add'),
        ],
      ),
    )..addCssClass('intent-primary');
    final window = Window(width: 200, height: 100, content: button)
      ..theme = blueprintDarkTheme;
    window.iconTheme.addAll(phosphorIcons);

    expect(icon.resolvedColor.value, 0xFFFFFFFF);
  });

  test('the color of the program is stronger than the color of the theme', () {
    final button = Button(
      icon: 'plus',
      iconColor: StateValue.constant(Color(0xFF123456)),
    );
    final window = Window(width: 200, height: 100, content: button)
      ..theme = blueprintDarkTheme;
    window.iconTheme.addAll(phosphorIcons);

    final icon = button.content! as Icon;
    expect(icon.resolvedColor.value, 0xFF123456);
  });

  test('the color of the program comes back when the icon has no color', () {
    final button = Button(
      icon: 'plus',
      iconColor: StateValue.constant(Color(0xFF123456)),
    );
    final window = Window(width: 200, height: 100, content: button)
      ..theme = blueprintDarkTheme;
    window.iconTheme.addAll(phosphorIcons);

    button.iconColor = null;

    final icon = button.content! as Icon;
    expect(icon.resolvedColor.value, 0xFFF6F7F9);
  });

  test('the icon is drawn in the color of the theme', () {
    final icon = Icon(iconName: 'plus');
    final window = Window(width: 200, height: 100, content: icon)
      ..theme = blueprintDarkTheme;
    window.iconTheme.addAll(phosphorIcons);

    expect(_fillOf(icon).value, 0xFFF6F7F9);
  });

  test('the icon of the button is drawn in the color of the theme', () {
    final button = Button(icon: 'plus');
    final window = Window(width: 200, height: 100, content: button)
      ..theme = blueprintDarkTheme;
    window.iconTheme.addAll(phosphorIcons);

    expect(_fillOf(button.content! as Icon).value, 0xFFF6F7F9);
  });
}
