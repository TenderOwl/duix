import 'package:duix/dui.dart';
import 'package:duix/icons.dart';
import 'package:duix/native.dart';

/// A window with the icons of Phosphor.
///
/// The window holds the theme of the icons, and the icons of the set come from
/// it: a control asks for an icon by its name, and the theme gives the picture
/// of it. The icon takes the color of the control that holds it, so a theme
/// paints the icons the way it paints the text.
///
/// The set of Phosphor has more than a thousand icons, and the theme knows
/// them by their names: `house`, `folder`, `gear`, `magnifying-glass` and so
/// on.
Future<void> main(List<String> args) async {
  final host = await SdlSkiaHost.initialize(
    diagnosticsEnabled: args.contains('--diagnostics'),
  );

  const names = [
    'house',
    'folder',
    'gear',
    'magnifying-glass',
    'bell',
    'trash',
    'x',
  ];

  final icon = Icon(iconName: 'plus', size: 32);
  final button = Button(icon: 'gear');
  final panel = StackPanel(
    spacing: 16,
    padding: const EdgeInsets.all(24),
    children: [
      Label(text: 'Иконки Phosphor', fontSize: 20),
      Box(
        orientation: Orientation.horizontal,
        spacing: 16,
        children: [
          for (final name in names) Icon(iconName: name, size: 32),
          icon,
        ],
      ),
      Box(
        orientation: Orientation.horizontal,
        spacing: 12,
        children: [
          Button(icon: 'plus'),
          Button(icon: 'trash'),
          button,
          Button(content: Label(text: 'Текст')),
        ],
      ),
      Label(
        text: 'Иконка берёт цвет контрола, который её держит.',
        fontSize: 13,
      ),
    ],
  );

  final window = Window(
    title: 'DUI — иконки',
    width: 640,
    height: 320,
    content: panel,
  );

  // The theme of the window holds the icons of the set.
  window.iconTheme.addAll(phosphorIcons);

  // The theme paints the icons the way it paints the text, so the icons of the
  // dark theme are light.
  window.theme = blueprintDarkTheme;

  try {
    if (args.contains('--smoke')) {
      await host.showWindow(window);
      window.updateLayout();

      // The icon takes the picture of the set from the theme of the window.
      if (icon.picture == null) {
        throw StateError('The icon did not take the picture of the set.');
      }

      // The icon keeps its sharpness at every size: the picture of the set is
      // a shape, not a picture of pixels, so the icon stands in a square.
      final size = icon.desiredSize;
      if (size.width != 32 || size.height != 32) {
        throw StateError('The icon does not stand in a square of its size.');
      }

      // The button shows the icon of the theme instead of its content.
      final buttonIcon = button.content;
      if (buttonIcon is! Icon || buttonIcon.iconName != 'gear') {
        throw StateError('The button did not show the icon of the theme.');
      }

      // The theme paints the icon in the color of the text of the program, and
      // the dark theme of Blueprint has a light text.
      if (icon.resolvedColor.value != 0xFFF6F7F9) {
        throw StateError('The icon did not take the color of the theme.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      print('Native icons smoke passed: 3 frames rendered.');
    } else {
      await host.runWindow(window);
    }
  } finally {
    host.dispose();
  }
}
